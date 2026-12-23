import Foundation
import CryptoKit
import Darwin

/// What the disk says about a file's data. A copy made in Finder shares it with the original until one of the two is
/// edited (an APFS clone), so deleting that copy frees nothing.
public struct SharedStorage: Sendable, Hashable {
    /// The same for every file that shares all of its data.
    public var id: UInt64
    /// How many files share all of it.
    public var users: Int

    public init(id: UInt64, users: Int) {
        self.id = id
        self.users = users
    }

    /// nil when the disk doesn't say: then the file counts as a copy of its own.
    init?(of url: URL) {
        var request = attrlist()
        request.bitmapcount = 5                                     // ATTR_BIT_MAP_COUNT
        request.forkattr = attrgroup_t(0x0000_0100 | 0x0000_1000)   // ATTR_CMNEXT_CLONEID | ATTR_CMNEXT_CLONE_REFCNT
        let options: UInt32 = 0x01 | 0x20                           // FSOPT_NOFOLLOW | FSOPT_ATTR_CMN_EXTENDED
        var buffer = [UInt8](repeating: 0, count: 64)
        let ok = buffer.withUnsafeMutableBytes { raw in getattrlist(url.path, &request, raw.baseAddress, raw.count, options) } == 0
        guard ok else { return nil }
        // The reply: a UInt32 length, the UInt64 id, the UInt32 count.
        let (length, id, users) = buffer.withUnsafeBytes {
            ($0.loadUnaligned(fromByteOffset: 0, as: UInt32.self), $0.loadUnaligned(fromByteOffset: 4, as: UInt64.self),
             $0.loadUnaligned(fromByteOffset: 12, as: UInt32.self))
        }
        guard length >= 16, id != 0 else { return nil }
        self.init(id: id, users: Int(users))
    }
}

public struct DuplicateFile: Sendable, Identifiable, Hashable {
    public var id: String { url.path }
    public var url: URL
    public var created: Date?
    public var modified: Date?
    public var storage: SharedStorage?

    public init(url: URL, created: Date? = nil, modified: Date? = nil, storage: SharedStorage? = nil) {
        self.url = url
        self.created = created
        self.modified = modified
        self.storage = storage
    }
}

/// Files with exactly the same content.
public struct DuplicateGroup: Sendable, Identifiable, Hashable {
    /// Content fingerprint (SHA-256).
    public var id: String
    public var size: Int64
    public var files: [DuplicateFile]
    /// The copy Kipple suggests keeping.
    public var keep: URL

    public init(id: String, size: Int64, files: [DuplicateFile], keep: URL) {
        self.id = id
        self.size = size
        self.files = files
        self.keep = keep
    }

    /// Space freed by removing every extra copy.
    public var wastedBytes: Int64 { freedBytes(keeping: keep) }

    /// Space freed by removing every file but this one. Files that share their data count once, and not at all
    /// while a file that stays still uses it: the kept copy, or one outside this group (in the Photos library, say).
    public func freedBytes(keeping kept: URL) -> Int64 {
        let keptID = files.first { $0.url == kept }?.storage?.id
        var copies: Int64 = 0
        var sharing: [UInt64: (here: Int, users: Int)] = [:]
        for file in files where file.url != kept {
            guard let storage = file.storage else { copies += 1; continue }
            if storage.id == keptID { continue }
            sharing[storage.id] = ((sharing[storage.id]?.here ?? 0) + 1, storage.users)
        }
        for (here, users) in sharing.values where users <= here { copies += 1 }
        return size * copies
    }

    /// Do some of these files share their data? Then removing them frees less than their sizes add up to.
    public var sharesStorage: Bool { wastedBytes < size * Int64(max(0, files.count - 1)) }
    public var extras: [DuplicateFile] { files.filter { $0.url != keep } }
}

/// Finds identical files: same size, then same first 64 KB, then same full fingerprint.
/// Reads file contents only to compare them; nothing is changed.
public enum DuplicateFinder {
    public static func find(in roots: [URL], minimumSize: Int64 = 4_096, progress: ScanProgress? = nil) async -> [DuplicateGroup] {
        // 1. Group by size (cheap). Hard links are one file under two names: removing one frees nothing,
        // so each file on disk (device + inode) is counted once.
        var bySize: [Int64: [DuplicateFile]] = [:]
        var seenInodes = Set<FileIdentity>()
        for root in roots {
            for file in files(in: root, minimumSize: minimumSize) {
                if let id = FileIdentity(file.file.url), !seenInodes.insert(id).inserted { continue }
                bySize[file.size, default: []].append(file.file)
            }
        }
        let sameSize = bySize.filter { $0.value.count > 1 }
        progress?.addJobs(sameSize.count)

        // 2 + 3. Fingerprint only the files that could match.
        // A few at a time (one per core): thousands of size groups must not become thousands of tasks.
        let work = Array(sameSize)
        let width = max(2, ProcessInfo.processInfo.activeProcessorCount)
        return await withTaskGroup(of: [DuplicateGroup].self, returning: [DuplicateGroup].self) { group in
            var next = 0
            func enqueue() {
                let (size, candidates) = work[next]
                next += 1
                group.addTask {
                    if Task.isCancelled { return [] }
                    let groups = Self.groupByContent(candidates, size: size)
                    progress?.completeJob(name: candidates.first?.url.lastPathComponent ?? "")
                    return groups
                }
            }
            while next < min(width, work.count) { enqueue() }
            var all: [DuplicateGroup] = []
            for await groups in group {
                all += groups
                if next < work.count { enqueue() }
            }
            return all.map { ($0, $0.wastedBytes) }
                .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.size > $1.0.size }
                .map { $0.0 }
        }
    }

    static func groupByContent(_ candidates: [DuplicateFile], size: Int64) -> [DuplicateGroup] {
        var byHead: [String: [DuplicateFile]] = [:]
        for file in candidates {
            guard let head = fingerprint(file.url, limit: 64 * 1024) else { continue }
            byHead[head, default: []].append(file)
        }
        var groups: [DuplicateGroup] = []
        for (_, sameHead) in byHead where sameHead.count > 1 {
            // Big files (videos, disk images) that start the same often end differently: compare the last
            // 64 KB before reading gigabytes.
            var candidates = sameHead
            if size > 16 * 1024 * 1024 {
                var byTail: [String: [DuplicateFile]] = [:]
                for file in sameHead {
                    guard let tail = tailFingerprint(file.url, size: size) else { continue }
                    byTail[tail, default: []].append(file)
                }
                candidates = byTail.values.filter { $0.count > 1 }.flatMap { $0 }
            }
            var byFull: [String: [DuplicateFile]] = [:]
            for file in candidates {
                // Files up to 64 KB are already fully hashed.
                let full = size <= 64 * 1024 ? fingerprint(file.url, limit: 64 * 1024) : fingerprint(file.url, limit: nil)
                guard let full else { continue }
                byFull[full, default: []].append(file)
            }
            for (hash, same) in byFull where same.count > 1 {
                let sorted = same.sorted { suggestKeep($0, over: $1) }
                let files = sorted.map { DuplicateFile(url: $0.url, created: $0.created, modified: $0.modified, storage: SharedStorage(of: $0.url)) }
                groups.append(DuplicateGroup(id: hash, size: size, files: files, keep: sorted[0].url))
            }
        }
        return groups
    }

    /// Keep the copy that looks like the "real" one: not named "copy"/"(2)", then the oldest.
    static func suggestKeep(_ a: DuplicateFile, over b: DuplicateFile) -> Bool {
        let aCopy = looksLikeCopy(a.url.deletingPathExtension().lastPathComponent)
        let bCopy = looksLikeCopy(b.url.deletingPathExtension().lastPathComponent)
        if aCopy != bCopy { return !aCopy }
        let aInDownloads = a.url.path.contains("/Downloads/"), bInDownloads = b.url.path.contains("/Downloads/")
        if aInDownloads != bInDownloads { return !aInDownloads }
        return (a.created ?? .distantFuture) < (b.created ?? .distantFuture)
    }

    static func looksLikeCopy(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower.range(of: #"(\(\d+\)|\scopy(\s\d+)?|\s[2-9])$"#, options: .regularExpression) != nil
            || lower.hasSuffix("-1") || lower.hasSuffix("_1")
    }

    static func tailFingerprint(_ url: URL, size: Int64) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let length = min(Int64(64 * 1024), size)
        guard (try? handle.seek(toOffset: UInt64(size - length))) != nil,
              let data = try? handle.read(upToCount: Int(length)) else { return nil }
        var hasher = SHA256()
        hasher.update(data: data)
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func fingerprint(_ url: URL, limit: Int?) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        var remaining = limit ?? .max
        while remaining > 0 {
            // Stop means stop: a 40 GB video mid-hash gives up at the next megabyte, not when it's done.
            if Task.isCancelled { return nil }
            let chunk = (try? handle.read(upToCount: min(1 << 20, remaining))) ?? nil
            guard let chunk, !chunk.isEmpty else { break }
            hasher.update(data: chunk)
            remaining -= chunk.count
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Folders that belong to a project's tools, not to the user: identical files there are normal, and
    /// removing one breaks the project.
    static let toolFolders: Set<String> = [
        "node_modules", "bower_components", "vendor", "pods", "carthage", "deriveddata", "build", ".build",
        "target", "dist", "venv", ".venv", "env", "site-packages", "__pycache__", ".gradle", ".tox", "elm-stuff",
    ]

    /// Folders photo, music and video apps keep their own media in. Their catalogs point at these exact files: a
    /// "duplicate" removed there shows up as missing in Lightroom, Capture One, Logic or Ableton.
    static let creativeFolders: Set<String> = ["audio music apps", "ableton", "garageband", "logic", "lightroom", "capture one"]
    static let catalogExtensions: Set<String> = ["lrcat", "lrdata", "cocatalog", "cosessiondb", "als", "logicx", "band",
                                                 "fcpbundle", "drp", "aep", "prproj"]

    /// Files that mark a folder as a code project: its copies are the project's (fixtures, assets, vendored code).
    static let projectMarkers: Set<String> = [".git", "package.json", "Package.swift", "Cargo.toml", "go.mod",
                                              "pyproject.toml", "Gemfile", "pom.xml", "build.gradle", "Podfile"]
    static let projectExtensions: Set<String> = ["xcodeproj", "xcworkspace"]

    /// A folder an app's catalog or project lives in (or a known media folder of such an app), or a code project.
    static func isCreativeLibrary(_ folder: URL) -> Bool {
        if creativeFolders.contains(folder.lastPathComponent.lowercased()) { return true }
        // Hidden names too: .git is how most projects are recognized.
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.contains { name in
            let ext = (name as NSString).pathExtension.lowercased()
            return catalogExtensions.contains(ext) || projectExtensions.contains(ext) || projectMarkers.contains(name)
        }
    }

    /// Regular files under a folder, skipping hidden files, packages (apps, Photos library), symlinks, cloud-only
    /// files, project tool folders and the folders of photo, music and video apps' catalogs.
    static func files(in root: URL, minimumSize: Int64) -> [(size: Int64, file: DuplicateFile)] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey,
                                      .totalFileAllocatedSizeKey, .creationDateKey, .contentModificationDateKey,
                                      .volumeIdentifierKey, .ubiquitousItemDownloadingStatusKey]
        // Stay on the drive the folder is on: a network share or a mounted disk image inside it is not looked through.
        let home = try? root.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier as? NSObject
        guard let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys,
                                                     options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var out: [(size: Int64, file: DuplicateFile)] = []
        while let next = e.nextObject() {
            if Task.isCancelled { return [] }
            guard let url = next as? URL, let v = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            // Project tool folders, and libraries apps manage (Music, TV): a "duplicate" there is the app's business,
            // and removing one breaks its library.
            if v.isDirectory == true, toolFolders.contains(url.lastPathComponent.lowercased()) || MediaLibrary.isAppManaged(url)
                || isCreativeLibrary(url) {
                e.skipDescendants()
                continue
            }
            if v.isDirectory == true {
                // Another drive mounted inside, or an iCloud folder whose contents aren't on this Mac (listing it
                // would fetch it from the network): skip it.
                let elsewhere = home != nil && (v.volumeIdentifier as? NSObject).map { !$0.isEqual(home) } == true
                if elsewhere || v.ubiquitousItemDownloadingStatus == .notDownloaded {
                    e.skipDescendants()
                    continue
                }
            }
            if v.isSymbolicLink == true || v.isRegularFile != true { continue }
            if PathGuard.isAlwaysProtected(url.path) { continue }
            let size = Int64(v.fileSize ?? 0)
            // Cloud-only placeholders have no data on this Mac: reading them would download them.
            guard size >= minimumSize, (v.totalFileAllocatedSize ?? 0) > 0 else { continue }
            out.append((size: size, file: DuplicateFile(url: url, created: v.creationDate, modified: v.contentModificationDate)))
        }
        return out
    }
}

/// Moves extra copies to the Trash and records them in History, so they can be put back.
public struct DuplicateRemover: Sendable {
    public let history: ChangeHistory
    public let trasher: any Trashing

    public init(history: ChangeHistory, trasher: any Trashing = FileTrasher()) {
        self.history = history
        self.trasher = trasher
    }

    public func trashExtras(of groups: [DuplicateGroup]) async -> (batch: ChangeBatch, failed: [(DuplicateFile, String)], historyError: String?) {
        var changes: [FileChange] = []
        var failed: [(DuplicateFile, String)] = []
        for group in groups {
            // Never remove the last copy, even if asked.
            guard FileManager.default.fileExists(atPath: group.keep.path) else {
                failed += group.extras.map { ($0, "The copy to keep is missing, so nothing was removed.") }
                continue
            }
            // The copy that stays must still be the same file: if it was edited or replaced since the search, the
            // extras may be the only copies of the original left.
            let kept = group.files.first { $0.url.path == group.keep.path }
            let keptNow = try? URL(fileURLWithPath: group.keep.path).resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            guard let keptNow, Int64(keptNow.fileSize ?? -1) == group.size,
                  kept?.modified == nil || keptNow.contentModificationDate == kept?.modified else {
                failed += group.extras.map { ($0, "The copy to keep changed since Kipple compared it, so nothing was removed. Look again first.") }
                continue
            }
            for extra in group.extras {
                if PathGuard.isAlwaysProtected(extra.url.path) {
                    failed.append((extra, "Kipple never touches this location."))
                    continue
                }
                // It must still be the file Kipple compared: same size, not modified since.
                // A fresh URL: Foundation caches resource values on a URL, and this one is from the search.
                let now = try? URL(fileURLWithPath: extra.url.path).resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                guard let now, Int64(now.fileSize ?? -1) == group.size,
                      extra.modified == nil || now.contentModificationDate == extra.modified else {
                    failed.append((extra, "It changed since Kipple compared it. Look again first."))
                    continue
                }
                do {
                    let reported = try trasher.trash(extra.url)
                    // If the Trash didn't say where it went, it's usually right at the top of ~/.Trash.
                    let guess = FileManager.default.homeDirectoryForCurrentUser
                        .appendingPathComponent(".Trash").appendingPathComponent(extra.url.lastPathComponent)
                    let trashed = reported ?? (FileManager.default.fileExists(atPath: guess.path) ? guess : nil)
                    changes.append(FileChange(kind: .trash, from: extra.url.path, to: trashed?.path ?? "", bytes: group.size,
                                              folderLabel: "Trash",
                                              fileNumber: trashed.flatMap { FileChange.fileNumber(at: $0.path) }))
                } catch {
                    failed.append((extra, (error as NSError).localizedDescription))
                }
            }
        }
        let batch = ChangeBatch(title: "Removed duplicate copies", changes: changes)
        var historyError: String?
        do { try await history.record(batch) } catch { historyError = historyNotSavedMessage }
        return (batch, failed, historyError)
    }
}

/// One file on disk, whatever its name: hard links share it.
struct FileIdentity: Hashable {
    let device: UInt64
    let inode: UInt64

    init?(_ url: URL) {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return nil }
        device = UInt64(bitPattern: Int64(st.st_dev))
        inode = UInt64(st.st_ino)
    }
}
