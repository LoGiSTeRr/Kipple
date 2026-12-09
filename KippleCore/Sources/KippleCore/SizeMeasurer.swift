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

        let errorFlag = OSAllocatedUnfairLock(initialState: false)
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in
                errorFlag.withLock { $0 = true }
                return true
            }
        ) else {
            m.rootUnreadable = true
            return m
        }

        var visited = 0
        var pendingFiles = 0
        var pendingBytes: Int64 = 0

        while let next = enumerator.nextObject() {
            guard let url = next as? URL else { continue }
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

            guard let v = try? url.resourceValues(forKeys: keySet) else {
                m.hadErrors = true
                continue
            }
            if v.isSymbolicLink == true { continue }

            if v.isDirectory == true {
                if !excluding.isEmpty && excluding.contains(url.path) {
                    enumerator.skipDescendants()
                } else if isDataless(url.path) {
                    m.placeholderCount += 1
                    enumerator.skipDescendants()
                }
                continue
            }

            let before = m.allocatedBytes
            add(v, to: &m, trackPlaceholders: trackPlaceholders)
            pendingFiles += 1
            pendingBytes += m.allocatedBytes - before
        }
        progress?.add(files: pendingFiles, bytes: pendingBytes)

        if errorFlag.withLock({ $0 }) { m.hadErrors = true }
        return m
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
