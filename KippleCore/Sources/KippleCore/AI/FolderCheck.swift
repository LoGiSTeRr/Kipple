import Foundation
import Darwin

/// Kipple's own look inside a folder, on this Mac, before anything AI analysis talked about can be removed. The AI
/// only sees names, sizes and dates, so it can be wrong; these rules don't depend on it:
///
/// - `keep`: something in the folder must never go to the Trash from here (a photo library, keys, saved passwords,
///   emails, a virtual machine, a code project that may exist only on this Mac, mostly the user's own files). The
///   AI can't overrule it.
/// - `cautions`: what the user should read before ticking it. Such a folder is never ticked by "Select all".
///
/// Read-only: names, sizes and dates, plus the git bookkeeping of code projects. Never follows links, never opens
/// cloud-only folders, stays on the folder's own drive.
public struct FolderCheck: Sendable, Equatable {
    /// Why Kipple never removes this folder. Nil when nothing speaks against it.
    public var keep: String?
    /// One short sentence each.
    public var cautions: [String] = []
    /// Space used on this disk by what was looked at.
    public var bytes: Int64 = 0
    /// The latest change to any file inside (seconds since 1970; 0 when there are no files).
    public var newest: TimeInterval = 0
    /// False when something couldn't be read, or it took too long.
    public var sawEverything = true

    public init() {}

    /// The cautions as one text for the list, or nil.
    public var caution: String? { cautions.isEmpty ? nil : cautions.joined(separator: " ") }

    /// How long one folder may take.
    public static let maxSeconds: TimeInterval = 120
    /// A folder something changed in this recently may still be in use.
    static let recentSeconds: TimeInterval = 2 * 86_400

    static let incompleteText = "Kipple couldn't look at everything in it."

    /// The words each caution always has, whatever its numbers and names.
    static let marks = [
        "It syncs with", "like your own", "passwords or keys in it", "keeps its sign-ins", "a code project in it",
        "changed in the last two days", "couldn't look at everything",
    ]

    /// Is this caution of a kind the user hasn't read yet (`shown`: the item's caution text)?
    static func isNew(_ caution: String, shown: String) -> Bool {
        guard let mark = marks.first(where: { caution.contains($0) }) else { return !shown.contains(caution) }
        return !shown.contains(mark)
    }

    /// Looks through one file or folder.
    /// - Parameters:
    ///   - originals: shared between checks of one round, so a project is only looked through once.
    ///   - now: for "changed in the last two days".
    public static func look(at url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            originals: OriginalFiles, now: Date = Date(),
                            seconds: TimeInterval = maxSeconds) -> FolderCheck {
        var walk = Walk(root: url, deadline: Date().addingTimeInterval(seconds))
        if let place = PersonalPlaces.reason(for: url, home: home) { walk.keep = place }
        walk.run()

        var check = FolderCheck()
        check.bytes = walk.bytes
        check.newest = walk.newest
        check.sawEverything = walk.sawEverything
        check.keep = walk.keep

        // Code projects: one that was never uploaded, or has work that wasn't, exists only here.
        if check.keep == nil {
            for project in walk.projects {
                if GitLook.mayHoldWorkOnlyHere(project) {
                    check.keep = "There's a code project in it that may exist only on this Mac (\(quoted(projectName(project))))."
                    break
                }
            }
        }

        // The user's own files. Copies a build tool made of files that are still in the project don't count.
        var own = walk.personal
        if !own.isEmpty && check.keep == nil {
            let known = originals.files(for: url)
            if !known.isEmpty { own.removeAll { known.hasOriginal(of: $0) } }
        }
        let ownBytes = own.reduce(Int64(0)) { $0 + $1.bytes }
        if check.keep == nil && !own.isEmpty {
            let half = walk.bytes > 0 && Double(ownBytes) >= 0.5 * Double(walk.bytes)
            if half || (own.count >= 200 && ownBytes >= 500_000_000) {
                check.keep = own.count == 1 && own[0].name == url.lastPathComponent
                    ? "It looks like one of your own files."
                    : half ? "Most of it looks like your own files: photos, videos, music or documents."
                    : "\(own.count.formatted()) files in it look like your own: photos, videos, music or documents."
            }
        }
        guard check.keep == nil else { return check }

        if let service = SyncedFolder.service(of: url, home: home) {
            check.cautions.append("It syncs with \(service), so removing it here can remove it on your other devices too.")
        }
        if let biggest = own.max(by: { ($0.bytes, $1.name) < ($1.bytes, $0.name) }) {
            check.cautions.append(own.count == 1
                ? "One file in it looks like your own (\(quoted(biggest.name)))."
                : "\(own.count.formatted()) files in it look like your own, like \(quoted(biggest.name)).")
        }
        if let secret = walk.secretFile {
            check.cautions.append("There may be passwords or keys in it (\(quoted(secret))).")
        }
        if walk.signIns {
            check.cautions.append("An app keeps its sign-ins in it, so you may have to sign in again.")
        }
        if let project = walk.projects.first {
            check.cautions.append("There's a code project in it (\(quoted(projectName(project)))).")
        }
        if walk.newest > now.timeIntervalSince1970 - recentSeconds {
            check.cautions.append("Something in it changed in the last two days, so it may still be in use.")
        }
        if !walk.sawEverything { check.cautions.append(incompleteText) }
        return check
    }

    static func quoted(_ name: String) -> String { "\u{201C}" + AIWire.clamp(name, 60) + "\u{201D}" }

    /// The folder a .git belongs to.
    static func projectName(_ gitPath: String) -> String {
        ((gitPath as NSString).deletingLastPathComponent as NSString).lastPathComponent
    }

    // MARK: - Names

    /// Libraries apps keep inside one folder or package.
    static let libraryExtensions: Set<String> = [
        "photoslibrary", "photolibrary", "migratedphotolibrary", "aplibrary", "musiclibrary", "tvlibrary",
        "imovielibrary", "theater", "fcpbundle", "logicx", "band", "lrlibrary", "lrcat", "cocatalog",
    ]
    static let machineExtensions: Set<String> = [
        "pvm", "vmwarevm", "utm", "sparsebundle", "sparseimage", "vdi", "vmdk", "qcow2", "vhd", "vhdx",
    ]
    static let machineNames: Set<String> = ["docker.raw", "data.img.raw", "diffdisk"]
    static let mailExtensions: Set<String> = ["pst", "ost", "olm", "mbox", "emlx"]
    static let keyExtensions: Set<String> = [
        "kdbx", "kdb", "keychain", "keychain-db", "p12", "pfx", "jks", "keystore", "ppk", "p8", "agilekeychain",
        "opvault", "1pux",
    ]
    static let keyNames: Set<String> = ["wallet.dat", "seed.seco", "id_rsa", "id_ed25519", "id_ecdsa", "id_dsa"]
    /// Android's own throwaway signing key: every sample project has one.
    static let harmlessKeyNames: Set<String> = ["debug.keystore"]
    static let passwordNames: Set<String> = ["login data", "logins.json", "key4.db", "places.sqlite", "signons.sqlite"]
    static let signInNames: Set<String> = ["cookies", "cookies.sqlite"]

    /// Photos, video, music: at least 100 KB (smaller ones are icons and sounds).
    static let mediaExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "webp", "bmp",
        "dng", "cr2", "cr3", "nef", "arw", "raf", "orf", "rw2", "pef", "srw",
        "mov", "mp4", "m4v", "avi", "mkv", "webm", "mts", "m2ts", "mxf", "braw", "r3d", "insv", "3gp", "wmv", "mpg", "mpeg",
        "mp3", "m4a", "wav", "aif", "aiff", "flac",
    ]
    /// Documents and projects of creative apps: at least 10 KB.
    static let documentExtensions: Set<String> = [
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key", "odt", "ods", "odp", "rtf", "epub",
        "psd", "psb", "ai", "indd", "sketch", "fig", "xd", "afdesign", "afphoto", "afpub", "procreate", "kra", "xcf",
        "blend", "c4d", "max", "ztl", "skp", "dwg", "dxf", "3dm", "rvt", "prproj", "aep", "drp", "als", "flp", "ptx", "cpr",
    ]

    /// The smallest file of this type that counts as the user's own, or nil for types that never do.
    static func ownFileMinimum(_ ext: String) -> Int64? {
        if mediaExtensions.contains(ext) { return 100_000 }
        if documentExtensions.contains(ext) { return 10_000 }
        return nil
    }

    /// Folders tools fill with other people's files: pictures, test keys and git folders in them aren't the user's.
    static let toolFolders: Set<String> = [
        "node_modules", "site-packages", "dist-packages", "pods", "carthage", "bower_components", ".cargo", ".rustup",
        ".gradle", ".m2", ".nuget", ".pnpm-store", ".yarn", ".npm", "deriveddata", "sourcepackages", ".build", ".venv",
        "venv", "__pycache__", ".bundle", "cellar", "caskroom",
    ]

    /// ".env" and the like, but not the examples projects ship.
    static func isSecretFile(_ name: String, ext: String) -> Bool {
        if ext == "pem" { return true }
        guard name == ".env" || name.hasPrefix(".env.") else { return false }
        return !["example", "sample", "template", "dist", "defaults"].contains { name.hasSuffix("." + $0) }
    }

    static func ext(_ lowercasedName: String) -> String {
        guard let dot = lowercasedName.lastIndex(of: "."), dot != lowercasedName.startIndex else { return "" }
        return String(lowercasedName[lowercasedName.index(after: dot)...])
    }

    // MARK: - The walk

    struct OwnFile: Sendable, Equatable {
        var name: String
        var ext: String
        /// The file's length (what a copy has in common with its original).
        var length: Int64
        /// Space used on this disk.
        var bytes: Int64
    }

    struct Walk {
        let root: URL
        let deadline: Date
        var keep: String?
        var bytes: Int64 = 0
        var newest: TimeInterval = 0
        var sawEverything = true
        var personal: [OwnFile] = []
        var secretFile: String?
        var signIns = false
        /// The .git entries of code projects.
        var projects: [String] = []

        /// Enough to decide; a folder with more of the user's own files than this is kept anyway.
        static let maxPersonal = 50_000
        static let maxProjects = 50

        init(root: URL, deadline: Date) {
            self.root = root
            self.deadline = deadline
        }

        /// How closely the current folder is looked at.
        private enum Zone { case open, tool, sealed }

        mutating func run() {
            guard let fts = FolderWalk.open(root.path) else {
                sawEverything = false
                return
            }
            defer { fts_close(fts) }

            // Already inside a tool's folder, like node_modules/.cache.
            let above = root.deletingLastPathComponent().pathComponents.map { $0.lowercased() }
            let start: Zone = above.contains(where: { FolderCheck.toolFolders.contains($0) }) ? .tool : .open
            var zone = start
            var zoneLevel = -1   // the level of the folder that changed the zone; -1: none did

            var visited = 0
            while let entry = fts_read(fts) {
                visited += 1
                if visited & 0x3FF == 0 && (Task.isCancelled || Date() >= deadline) {
                    sawEverything = false
                    break
                }
                let e = entry.pointee
                let level = Int(e.fts_level)
                switch Int32(e.fts_info) {
                case FTS_D:
                    if let st = e.fts_statp, st.pointee.st_flags & SizeMeasurer.datalessFlag != 0 {
                        // Never list a cloud-only folder: macOS would fetch it from the network.
                        _ = fts_set(fts, entry, FTS_SKIP)
                        continue
                    }
                    guard zone != .sealed else { continue }
                    let name = FolderWalk.name(e.fts_path)
                    let lower = name.lowercased()
                    let ext = FolderCheck.ext(lower)
                    lookAtFolder(name, ext: ext)
                    guard zone == .open else { continue }
                    if lower == ".git" {
                        if projects.count < Self.maxProjects { projects.append(String(cString: e.fts_path)) }
                        zone = .sealed
                        zoneLevel = level
                    } else if ext == "app" || ext == "framework" {
                        zone = .sealed
                        zoneLevel = level
                    } else if FolderCheck.toolFolders.contains(lower) {
                        zone = .tool
                        zoneLevel = level
                    }
                case FTS_DP:
                    if level == zoneLevel {
                        zone = start
                        zoneLevel = -1
                    }
                case FTS_F, FTS_DEFAULT:
                    guard let st = e.fts_statp else {
                        sawEverything = false
                        continue
                    }
                    let allocated = Int64(st.pointee.st_blocks) * 512
                    bytes += allocated
                    newest = max(newest, TimeInterval(st.pointee.st_mtimespec.tv_sec))
                    if zone == .open && keep == nil {
                        lookAtFile(FolderWalk.name(e.fts_path), length: Int64(st.pointee.st_size), allocated: allocated,
                                   path: e.fts_path)
                    }
                case FTS_DNR, FTS_ERR, FTS_NS:
                    sawEverything = false
                default:
                    break   // links (never followed), cycles
                }
            }
        }

        private mutating func lookAtFolder(_ name: String, ext: String) {
            guard keep == nil else { return }
            if FolderCheck.libraryExtensions.contains(ext) {
                keep = "There's a photo, music or video library in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.machineExtensions.contains(ext) {
                keep = "There's a virtual machine or a disk image in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.mailExtensions.contains(ext) {
                keep = "There are emails in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.keyExtensions.contains(ext) {
                keep = "There are passwords or keys in it (\(FolderCheck.quoted(name)))."
            }
        }

        private mutating func lookAtFile(_ name: String, length: Int64, allocated: Int64, path: UnsafeMutablePointer<CChar>) {
            let lower = name.lowercased()
            let ext = FolderCheck.ext(lower)
            if FolderCheck.libraryExtensions.contains(ext) {
                keep = "There's a photo, music or video library in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.keyNames.contains(lower)
                        || (FolderCheck.keyExtensions.contains(ext) && !FolderCheck.harmlessKeyNames.contains(lower)) {
                keep = "There are passwords or keys in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.passwordNames.contains(lower) {
                keep = "There are saved passwords, bookmarks or history in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.mailExtensions.contains(ext) {
                keep = "There are emails in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.machineExtensions.contains(ext) || FolderCheck.machineNames.contains(lower) {
                keep = "There's a virtual machine or a disk image in it (\(FolderCheck.quoted(name)))."
            } else if FolderCheck.signInNames.contains(lower) {
                signIns = true
            } else if FolderCheck.isSecretFile(lower, ext: ext) {
                if secretFile == nil { secretFile = name }
            } else if lower == ".git" {
                // A worktree or submodule: a file that points at the project's real .git.
                if projects.count < Self.maxProjects { projects.append(String(cString: path)) }
            } else if let minimum = FolderCheck.ownFileMinimum(ext), length >= minimum, personal.count < Self.maxPersonal {
                personal.append(OwnFile(name: name, ext: ext, length: length, bytes: allocated))
            }
        }
    }
}

// MARK: - Walking

/// The one way FolderCheck opens a folder: links are reported, never followed, and it stays on one drive.
enum FolderWalk {
    static func open(_ path: String) -> UnsafeMutablePointer<FTS>? {
        path.withCString { cPath in
            let copy = strdup(cPath)
            defer { free(copy) }   // fts copies the name into its own entry
            var argv: [UnsafeMutablePointer<CChar>?] = [copy, nil]
            return fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil)
        }
    }

    /// The last part of a path.
    static func name(_ path: UnsafeMutablePointer<CChar>) -> String {
        guard let slash = strrchr(path, 0x2F), slash[1] != 0 else { return (String(cString: path) as NSString).lastPathComponent }
        return String(cString: slash + 1)
    }

    /// Which file or folder is at a path, whatever its name: a folder that was deleted and made again, or swapped
    /// for another one, has a different number. (Not the drive's number: that can change when the Mac restarts.)
    static func identity(_ url: URL) -> String? {
        var st = stat()
        guard lstat(url.path, &st) == 0 else { return nil }
        return String(st.st_ino)
    }
}

// MARK: - Copies made by build tools

/// The user's own files that are still in the project around a folder: a render or web build copies pictures and
/// videos out of the project, and those copies aren't worth keeping. Looks through each project once. Folders that
/// could be removed in the same round (`leavingOut`) and build output never count as the original.
public final class OriginalFiles: @unchecked Sendable {
    struct Index: Sendable {
        /// "length.ext" → the lowercased names without extension.
        var names: [String: [String]] = [:]
        var isEmpty: Bool { names.isEmpty }

        static func key(_ length: Int64, _ ext: String) -> String { "\(length).\(ext)" }

        static func stem(_ lowercasedName: String, ext: String) -> String {
            String(lowercasedName.dropLast(ext.count + 1))
        }

        /// Same length and type, and the same name, the name with something added ("logo.3f9a.png"), or nothing but
        /// a hash.
        func hasOriginal(of file: FolderCheck.OwnFile) -> Bool {
            guard let stems = names[Self.key(file.length, file.ext)] else { return false }
            let name = Self.stem(file.name.lowercased(), ext: file.ext)
            if name.count >= 16 && name.allSatisfy(\.isHexDigit) { return true }
            return stems.contains { !$0.isEmpty && name.hasPrefix($0) }
        }
    }

    static let maxFiles = 200_000
    static let maxSeconds: TimeInterval = 15
    /// Build output: what's in there is a copy itself.
    static let outputFolders: Set<String> = [
        "dist", "build", "out", "output", ".next", ".nuxt", ".output", ".cache", "coverage", "target", "tmp", "temp",
        ".turbo", ".parcel-cache", ".git", ".trash", "release", "releases",
    ]

    private let home: URL
    private let leavingOut: Set<String>
    private let lock = NSLock()
    private var byProject: [String: Index] = [:]

    /// - Parameter leavingOut: paths of everything that could go in the same round.
    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, leavingOut: [String]) {
        self.home = home
        self.leavingOut = Set(leavingOut)
    }

    /// The originals around a folder; empty when it isn't in a project.
    func files(for url: URL) -> Index {
        guard let project = Self.project(around: url, home: home) else { return Index() }
        // Other folders of the same project wait here instead of looking through it again.
        return lock.withLock {
            if let known = byProject[project.path] { return known }
            let made = Self.index(project, leavingOut: leavingOut)
            byProject[project.path] = made
            return made
        }
    }

    /// The nearest folder up to three levels above with project files in it (package.json, .git, …), never home.
    static func project(around url: URL, home: URL) -> URL? {
        let homePath = home.standardizedFileURL.path
        var dir = url
        for _ in 0..<3 {
            dir = dir.deletingLastPathComponent()
            guard dir.standardizedFileURL.path.hasPrefix(homePath + "/") else { return nil }
            if !DigestBuilder.listNames(dir).isEmpty { return dir }
        }
        return nil
    }

    static func index(_ project: URL, leavingOut: Set<String>) -> Index {
        var out = Index()
        guard let fts = FolderWalk.open(project.path) else { return out }
        defer { fts_close(fts) }
        let deadline = Date().addingTimeInterval(maxSeconds)
        var files = 0
        var visited = 0
        while let entry = fts_read(fts) {
            visited += 1
            if visited & 0x3FF == 0 && Date() >= deadline { break }
            let e = entry.pointee
            switch Int32(e.fts_info) {
            case FTS_D:
                guard e.fts_level > 0 else { continue }
                let cloudOnly = e.fts_statp.map { $0.pointee.st_flags & SizeMeasurer.datalessFlag != 0 } ?? false
                let name = FolderWalk.name(e.fts_path).lowercased()
                if cloudOnly || outputFolders.contains(name) || FolderCheck.toolFolders.contains(name)
                    || leavingOut.contains(String(cString: e.fts_path)) {
                    _ = fts_set(fts, entry, FTS_SKIP)
                }
            case FTS_F:
                files += 1
                if files > maxFiles { return out }
                guard let st = e.fts_statp else { continue }
                let name = FolderWalk.name(e.fts_path).lowercased()
                let ext = FolderCheck.ext(name)
                let length = Int64(st.pointee.st_size)
                guard let minimum = FolderCheck.ownFileMinimum(ext), length >= minimum,
                      !leavingOut.contains(String(cString: e.fts_path)) else { continue }
                out.names[Index.key(length, ext), default: []].append(Index.stem(name, ext: ext))
            default:
                break
            }
        }
        return out
    }
}

// MARK: - Code projects

/// Reads a project's git bookkeeping (never its files) to tell whether everything in it was uploaded somewhere.
enum GitLook {
    /// True when there's no server for this project, a branch isn't on it as it is here, or work was set aside
    /// ("stash"). When in doubt: true.
    static func mayHoldWorkOnlyHere(_ gitPath: String) -> Bool {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: gitPath, isDirectory: &isFolder) else { return true }
        // A file: the real .git is elsewhere and keeps the commits.
        guard isFolder.boolValue else { return false }
        guard let config = text(gitPath + "/config"), config.contains("[remote \"") else { return true }
        // A newer way of storing branches that this doesn't read.
        if FileManager.default.fileExists(atPath: gitPath + "/reftable") { return true }
        if FileManager.default.fileExists(atPath: gitPath + "/refs/stash") { return true }

        var here: [String: String] = [:]
        var uploaded = Set<String>()
        for line in (text(gitPath + "/packed-refs") ?? "").split(separator: "\n") {
            guard let space = line.firstIndex(of: " ") else { continue }
            let commit = String(line[..<space])
            let name = String(line[line.index(after: space)...])
            if name == "refs/stash" { return true }
            if name.hasPrefix("refs/heads/") { here[String(name.dropFirst("refs/heads/".count))] = commit }
            if name.hasPrefix("refs/remotes/") { uploaded.insert(commit) }
        }
        // Loose files are newer than the packed list.
        for (name, commit) in refs(gitPath + "/refs/heads") { here[name] = commit }
        for (_, commit) in refs(gitPath + "/refs/remotes") { uploaded.insert(commit) }
        return here.values.contains { !uploaded.contains($0) }
    }

    private static func refs(_ folder: String) -> [String: String] {
        var out: [String: String] = [:]
        guard let names = FileManager.default.enumerator(atPath: folder) else { return out }
        var seen = 0
        while let name = names.nextObject() as? String {
            seen += 1
            if seen > 20_000 { break }
            guard let commit = text(folder + "/" + name)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  commit.count >= 40, commit.allSatisfy(\.isHexDigit) else { continue }
            out[name] = commit
        }
        return out
    }

    /// A small text file, or nil (also for folders).
    private static func text(_ path: String) -> String? {
        var st = stat()
        guard lstat(path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG, st.st_size <= 50_000_000 else { return nil }
        return (try? Data(contentsOf: URL(fileURLWithPath: path))).map { String(decoding: $0, as: UTF8.self) }
    }
}

// MARK: - Places by name

/// Folders where apps keep the user's own history, settings and saves. Never removable from AI analysis, and neither
/// is a folder that contains one.
enum PersonalPlaces {
    /// `inside`: also everything in it (false: only the folder itself, as other tools keep caches in there).
    static let all: [(path: String, what: String, inside: Bool)] = {
        var out: [(path: String, what: String, inside: Bool)] = [
            ("~/.claude", "Your Claude Code history and settings are in it.", true),
            ("~/.codex", "Your Codex history and settings are in it.", true),
            ("~/.gemini", "Your Gemini history and settings are in it.", true),
            ("~/.cursor", "Your Cursor history and settings are in it.", false),
            ("~/.cursor/projects", "Your Cursor history is in it.", true),
            ("~/.cursor/worktrees", "Copies of your projects are in it, perhaps with changes you never committed.", true),
            // Cursor has been called Grok Build since November 30, 2026, and its new window keeps chats here.
            ("~/.grok", "Your Grok Build history and settings are in it.", true),
            ("~/.copilot", "Your Copilot history and settings are in it.", true),
            ("~/.openclaw", "Your OpenClaw history and settings are in it.", true),
            ("~/.codeium", "Your Windsurf history and settings are in it.", true),
            ("~/.devin", "Your Devin settings are in it.", true),
            ("~/.continue", "Your Continue history and settings are in it.", true),
            ("~/.local/share/opencode", "Your OpenCode history is in it.", true),
            ("~/Library/Application Support/Zed/threads", "Your Zed history is in it.", true),
            ("~/.config", "The settings of many tools are in it.", false),
            ("~/Library/Application Support/Claude", "Your Claude history and settings are in it.", false),
            ("~/Library/Application Support/MobileSync", "Your iPhone and iPad backups are in it.", true),
            ("~/Library/Application Support/minecraft/saves", "Your Minecraft worlds are in it.", true),
            ("~/Library/Application Support/Steam/userdata", "Your saved games are in it.", true),
            ("~/Library/Application Support/obsidian", "Your Obsidian settings are in it.", false),
            ("~/Library/Application Support/Anki2", "Your Anki cards are in it.", true),
            // The stores of sync apps: removing them loses what isn't uploaded yet.
            ("~/Library/Application Support/Google/DriveFS", "Files Google Drive hasn't uploaded yet can be in it.", true),
            ("~/.dropbox", "Files Dropbox hasn't uploaded yet can be in it.", true),
            ("~/.pcloud", "Files pCloud hasn't uploaded yet can be in it.", true),
        ]
        for editor in ["Code", "Code - Insiders", "Cursor", "Grok Build", "Windsurf", "Devin", "VSCodium"] {
            out.append(("~/Library/Application Support/\(editor)/User", "Your settings and history of an editor are in it.", true))
        }
        return out
    }()

    static func reason(for url: URL, home: URL) -> String? {
        let path = PathGuard.canonicalComponents(ofItemAt: url.path)
        for place in all {
            let raw = PathPattern.expandTilde(place.path, home: home)
            let comps = PathGuard.canonicalPatternComponents(raw)
            let isPlace = path.count == comps.count && PathGuard.equalPrefix(comps, of: path)
            let isInside = path.count > comps.count && PathGuard.equalPrefix(comps, of: path)
            let holdsIt = path.count < comps.count && PathGuard.equalPrefix(path, of: comps)
            if isPlace || (isInside && place.inside) || (holdsIt && PathPattern.probe(raw) != .missing) { return place.what }
        }
        return nil
    }
}

/// Wallets, password managers, mail and messengers. Kipple shows how big they are, but never describes them to the
/// AI (not even their names) and never offers to remove them.
public enum PrivatePlaces {
    static let all: [(pattern: String, name: String)] = {
        var out: [(pattern: String, name: String)] = [
            ("~/Library/Ethereum", "Ethereum"), ("~/.electrum", "Electrum"), ("~/.sparrow", "Sparrow"),
            ("~/.walletwasabi", "Wasabi"), ("~/.bitmonero", "Monero"), ("~/.bitcoin", "Bitcoin"),
            ("~/Library/Thunderbird", "Thunderbird"),
        ]
        func add(_ parent: String, _ places: [(String, String)]) {
            for place in places { out.append((pattern: "~/Library/\(parent)/\(place.0)", name: place.1)) }
        }
        // Wallets
        add("Application Support", [
            ("Exodus", "Exodus"), ("Bitcoin", "Bitcoin"), ("Litecoin", "Litecoin"), ("Dogecoin", "Dogecoin"),
            ("DashCore", "Dash"), ("Ledger Live", "Ledger Live"), ("atomic", "Atomic Wallet"), ("@trezor", "Trezor"),
            ("Daedalus*", "Daedalus"),
        ])
        // Password managers
        add("Application Support", [
            ("1Password*", "1Password"), ("Bitwarden", "Bitwarden"), ("KeePassXC", "KeePassXC"), ("Dashlane", "Dashlane"),
            ("Enpass", "Enpass"), ("Proton Pass", "Proton Pass"), ("LastPass*", "LastPass"),
        ])
        add("Containers", [
            ("com.1password.*", "1Password"), ("com.bitwarden.*", "Bitwarden"), ("com.dashlane.*", "Dashlane"),
            ("in.sinew.Enpass*", "Enpass"), ("me.proton.pass*", "Proton Pass"),
        ])
        add("Group Containers", [("*.com.1password*", "1Password"), ("*.com.agilebits*", "1Password")])
        // Mail
        add("Application Support", [
            ("Thunderbird", "Thunderbird"), ("Spark", "Spark"), ("Spark Desktop", "Spark"), ("Airmail*", "Airmail"),
            ("MailMate", "MailMate"), ("Superhuman", "Superhuman"),
        ])
        add("Containers", [
            ("com.microsoft.Outlook", "Outlook"), ("com.readdle.smartemail*", "Spark"), ("com.readdle.spark*", "Spark"),
            ("it.bloop.airmail*", "Airmail"), ("com.mimestream.*", "Mimestream"),
        ])
        add("Group Containers", [("UBF8T346G9.Office", "Outlook and Office")])   // Outlook's emails are in it
        // Messengers
        add("Application Support", [
            ("Signal", "Signal"), ("Telegram Desktop", "Telegram"), ("WhatsApp", "WhatsApp"), ("Viber*", "Viber"),
            ("Skype*", "Skype"), ("Threema*", "Threema"), ("Session", "Session"),
            ("Keybase", "Keybase"), ("Element", "Element"),
        ])
        add("Containers", [
            ("ru.keepcoder.Telegram", "Telegram"), ("net.whatsapp.*", "WhatsApp"), ("com.tencent.xinWeChat*", "WeChat"),
            ("com.tencent.qq*", "QQ"), ("com.tencent.WeWork*", "WeCom"), ("jp.naver.line.mac", "LINE"),
        ])
        add("Group Containers", [("*keepcoder.Telegram", "Telegram"), ("group.net.whatsapp.*", "WhatsApp")])
        return out
    }()

    /// The app a folder belongs to, or nil when it's in none of these places.
    public static func name(for url: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        let path = PathGuard.canonicalComponents(ofItemAt: url.path)
        let base = PathGuard.components(PathGuard.canonicalPath(home.path))
        for place in all {
            // Only "~/…" patterns: the home folder is resolved once, the rest is compared part by part.
            let pattern = base + PathGuard.components(String(place.pattern.dropFirst(2)))
            if PathGuard.prefixMatches(pattern: pattern, path: path) { return place.name }
        }
        return nil
    }
}

/// Folders that are kept the same on other devices or in a cloud.
enum SyncedFolder {
    /// The service's name for the warning, or nil.
    static func service(of url: URL, home: URL) -> String? {
        let path = PathGuard.canonicalComponents(ofItemAt: url.path)
        let base = PathGuard.components(PathGuard.canonicalPath(home.path))
        guard path.count > base.count, PathGuard.equalPrefix(base, of: path) else { return nil }
        let below = Array(path[base.count...])
        let first = below[0].lowercased()

        if first == "library", below.count > 1 {
            let second = below[1].lowercased()
            if second == "mobile documents" { return "iCloud Drive" }
            if second == "cloudstorage" { return below.count > 2 ? cloudName(below[2]) : "a cloud drive" }
        }
        let known: [(prefix: String, name: String)] = [
            ("dropbox", "Dropbox"), ("google drive", "Google Drive"), ("googledrive", "Google Drive"), ("my drive", "Google Drive"),
            ("onedrive", "OneDrive"), ("nextcloud", "Nextcloud"), ("owncloud", "ownCloud"), ("creative cloud files", "Creative Cloud"),
            ("icloud drive", "iCloud Drive"), ("proton drive", "Proton Drive"), ("megasync", "MEGA"), ("box sync", "Box"),
            ("synology", "Synology Drive"),
        ]
        if let match = known.first(where: { first.hasPrefix($0.prefix) }) { return match.name }
        switch first {
        case "mega": return "MEGA"
        case "box": return "Box"
        case "sync": return "Sync"
        default: break
        }
        // Syncthing leaves a marker in every folder it keeps in sync.
        var dir = url
        for _ in 0..<below.count {
            if PathPattern.probe(dir.appendingPathComponent(".stfolder").path) == .exists { return "Syncthing" }
            dir = dir.deletingLastPathComponent()
        }
        // iCloud Drive's "Desktop & Documents Folders".
        if first == "desktop" || first == "documents",
           (try? url.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem == true {
            return "iCloud Drive"
        }
        return nil
    }

    /// "GoogleDrive-name@example.com" → "Google Drive".
    static func cloudName(_ folder: String) -> String {
        let name = folder.lowercased()
        if name.hasPrefix("googledrive") { return "Google Drive" }
        if name.hasPrefix("dropbox") { return "Dropbox" }
        if name.hasPrefix("onedrive") { return "OneDrive" }
        if name.hasPrefix("box") { return "Box" }
        return "a cloud drive"
    }
}
