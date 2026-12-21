import Foundation
import Darwin
import os

public struct SizeMeasurement: Sendable, Equatable {
    /// Real space used on this disk (URLResourceKey.totalFileAllocatedSizeKey).
    public var allocatedBytes: Int64 = 0
    /// Sum of file lengths.
    public var logicalBytes: Int64 = 0
    public var fileCount: Int = 0
    /// Cloud-only data that's listed here but not stored on this Mac.
    public var placeholderBytes: Int64 = 0
    public var placeholderCount: Int = 0
    /// Some folders inside couldn't be read.
    public var hadErrors = false
    /// The root itself couldn't be read.
    public var rootUnreadable = false
    public var cancelled = false
    /// The latest change to any file inside (seconds since 1970), for "unchanged in three months".
    public var newestModification: TimeInterval = 0

    public init() {}

    /// Nothing could be measured because macOS refused to let us look.
    public var couldNotRead: Bool { rootUnreadable || (hadErrors && fileCount == 0 && allocatedBytes == 0) }
}

/// Live progress, shared between scanner tasks and the UI.
public final class ScanProgress: Sendable {
    public struct Snapshot: Sendable, Equatable {
        public var filesVisited = 0
        public var bytesMeasured: Int64 = 0
        public var completedJobs = 0
        public var totalJobs = 0
        public var currentName = ""
        public init() {}

        public var fraction: Double {
            totalJobs == 0 ? 0 : min(1, Double(completedJobs) / Double(totalJobs))
        }
    }

    private let state = OSAllocatedUnfairLock(initialState: Snapshot())

    public init() {}

    public var snapshot: Snapshot { state.withLock { $0 } }

    public func add(files: Int, bytes: Int64) {
        state.withLock { $0.filesVisited += files; $0.bytesMeasured += bytes }
    }

    public func addJobs(_ n: Int) { state.withLock { $0.totalJobs += n } }

    public func completeJob(name: String) {
        state.withLock { $0.completedJobs += 1; $0.currentName = name }
    }

    public func setCurrent(_ name: String) { state.withLock { $0.currentName = name } }
}

public enum SizeMeasurer {
    /// `SF_DATALESS` from sys/stat.h: a cloud placeholder whose contents aren't on this Mac.
    static let datalessFlag: UInt32 = 0x4000_0000

    private static let baseKeys: [URLResourceKey] = [
        .isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileSizeKey
    ]
    private static let cloudKeys: [URLResourceKey] = baseKeys + [.ubiquitousItemDownloadingStatusKey]

    /// Measure the real on-disk size of a file or folder.
    ///
    /// - Never follows symlinks (a symlink counts as zero).
    /// - Skips iCloud/File Provider placeholders, and never descends into dataless folders
    ///   (that would make macOS fetch listings from the network).
    /// - Skips any folder whose path is in `excluding` (used to avoid double counting).
    /// - Cancellable: checks `Task.isCancelled` periodically.
    public static func measure(
        _ root: URL,
        excluding: Set<String> = [],
        trackPlaceholders: Bool = false,
        progress: ScanProgress? = nil
    ) -> SizeMeasurement {
        var m = SizeMeasurement()
        // Match exclusions however macOS spells the path (/var vs /private/var, symlinks).
        let excluding = Set(excluding.flatMap { PathKey.variants(of: $0) })
        let keys = trackPlaceholders ? cloudKeys : baseKeys
        let keySet = Set(keys)

        guard let rootValues = try? root.resourceValues(forKeys: keySet) else {
            m.rootUnreadable = PathPattern.probe(root.path) != .missing
            return m
        }
        if rootValues.isSymbolicLink == true { return m }
        if rootValues.isDirectory != true {
            add(rootValues, to: &m, trackPlaceholders: trackPlaceholders)
            progress?.add(files: 1, bytes: Int64(rootValues.totalFileAllocatedSize ?? 0))
            return m
        }
        if isDataless(root.path) {
            m.placeholderCount += 1
            return m
        }

        walk(root.path, excluding: excluding, trackPlaceholders: trackPlaceholders, progress: progress, into: &m)
        return m
    }

    /// The walk itself, with fts: one lstat per entry gives size, allocation and the dataless flag at once
    /// (about 3x faster than FileManager's enumerator with resource keys, which builds a URL per file).
    /// Physical walk: symlinks are reported, never followed. It stays on the folder's own drive (FTS_XDEV): a network
    /// share or a mounted disk image inside a measured folder is not this Mac's space, and walking it can take ages.
    private static func walk(_ path: String, excluding: Set<String>, trackPlaceholders: Bool,
                             progress: ScanProgress?, into m: inout SizeMeasurement) {
        let opened: UnsafeMutablePointer<FTS>? = path.withCString { cPath in
            let copy = strdup(cPath)
            defer { free(copy) }   // fts copies the name into its own entry
            var argv: [UnsafeMutablePointer<CChar>?] = [copy, nil]
            return fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil)
        }
        guard let fts = opened else {
            m.rootUnreadable = true
            return
        }
        defer { fts_close(fts) }

        var visited = 0
        var pendingFiles = 0
        var pendingBytes: Int64 = 0

        while let entry = fts_read(fts) {
            visited += 1
            if visited & 0x3FF == 0 {
                progress?.add(files: pendingFiles, bytes: pendingBytes)
                pendingFiles = 0
                pendingBytes = 0
                if Task.isCancelled {
                    m.cancelled = true
                    break
                }
            }
            let e = entry.pointee
            switch Int32(e.fts_info) {
            case FTS_D:
                guard e.fts_level > 0 else { continue }
                if !excluding.isEmpty && excluding.contains(String(cString: e.fts_path)) {
                    _ = fts_set(fts, entry, FTS_SKIP)
                } else if let st = e.fts_statp, st.pointee.st_flags & datalessFlag != 0 {
                    // Never list a cloud-only folder: that would make macOS fetch it from the network.
                    m.placeholderCount += 1
                    _ = fts_set(fts, entry, FTS_SKIP)
                }
            case FTS_F, FTS_DEFAULT:
                guard let st = e.fts_statp else {
                    m.hadErrors = true
                    continue
                }
                let allocated = Int64(st.pointee.st_blocks) * 512
                let logical = Int64(st.pointee.st_size)
                if trackPlaceholders && (st.pointee.st_flags & datalessFlag != 0 || (allocated == 0 && logical > 0)) {
                    m.placeholderBytes += logical
                    m.placeholderCount += 1
                    continue
                }
                m.allocatedBytes += allocated
                m.logicalBytes += logical
                m.fileCount += 1
                m.newestModification = max(m.newestModification, TimeInterval(st.pointee.st_mtimespec.tv_sec))
                pendingFiles += 1
                pendingBytes += allocated
            case FTS_DNR, FTS_ERR, FTS_NS:
                m.hadErrors = true
            default:
                break   // FTS_DP (leaving a folder), FTS_SL/FTS_SLNONE (symlinks), FTS_DC (a cycle), FTS_DOT
            }
        }
        progress?.add(files: pendingFiles, bytes: pendingBytes)
    }

    private static func add(_ v: URLResourceValues, to m: inout SizeMeasurement, trackPlaceholders: Bool) {
        let allocated = Int64(v.totalFileAllocatedSize ?? 0)
        let logical = Int64(v.fileSize ?? 0)
        if trackPlaceholders {
            let notDownloaded = v.ubiquitousItemDownloadingStatus == .notDownloaded
            if notDownloaded || (allocated == 0 && logical > 0) {
                m.placeholderBytes += logical
                m.placeholderCount += 1
                return
            }
        }
        m.allocatedBytes += allocated
        m.logicalBytes += logical
        m.fileCount += 1
    }

    static func isDataless(_ path: String) -> Bool {
        var st = stat()
        guard lstat(path, &st) == 0 else { return false }
        return (st.st_flags & datalessFlag) != 0
    }
}
