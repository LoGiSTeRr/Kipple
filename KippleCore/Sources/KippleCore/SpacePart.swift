import Foundation

/// Something with a place on the disk and a measured size: an app, a folder, a big file. The jar makes its stones of
/// these, so every stone is a real thing with a name.
public struct SpacePart: Sendable, Hashable, Identifiable {
    public var name: String
    public var url: URL
    public var bytes: Int64
    /// Lets the UI show the app's name and icon: the app itself, or the app a folder belongs to.
    public var bundleID: String?
    /// The big things inside, biggest first. Together they can be less than `bytes`: the rest is small.
    public var inside: [SpacePart]

    public init(name: String, url: URL, bytes: Int64, bundleID: String? = nil, inside: [SpacePart] = []) {
        self.name = name
        self.url = url
        self.bytes = bytes
        self.bundleID = bundleID
        self.inside = inside
    }

    public var id: String { url.path }

    /// How far below a measured folder big things are looked for, and how big they have to be.
    static let breakdown = Breakdown(levels: 5, minimumBytes: 1_000_000_000)

    /// A measured folder (or file) as a part, with what's big inside it.
    init(url: URL, name: String? = nil, measured m: SizeMeasurement) {
        self.init(name: name ?? PartName.readable(url), url: url, bytes: m.allocatedBytes,
                  bundleID: PartName.bundleID(of: url),
                  inside: PartName.isPackage(url) ? [] : m.inside.map(SpacePart.init(node:)))
    }

    /// Something on Kipple's list, as one thing.
    init(found result: CulpritResult) {
        let first = result.items.lazy.compactMap(\.url).first
        self.init(name: result.culprit.name, url: first ?? URL(fileURLWithPath: "/", isDirectory: true), bytes: result.totalBytes,
                  bundleID: result.items.lazy.compactMap(\.bundleID).first)
    }

    private init(node: SizeNode) {
        let url = URL(fileURLWithPath: node.path, isDirectory: node.isDirectory)
        self.init(name: PartName.readable(url), url: url, bytes: node.bytes,
                  bundleID: PartName.bundleID(of: url),
                  // An app, a photo library or a project file is one thing to the person who owns it.
                  inside: PartName.isPackage(url) ? [] : node.inside.map(SpacePart.init(node:)))
    }

    /// Without what's explained somewhere else (AI analysis's answers have stones of their own), so nothing is in the
    /// jar twice.
    func subtracting(_ explained: [(path: String, bytes: Int64)]) -> SpacePart {
        let mine = explained.filter { $0.path == url.path || $0.path.hasPrefix(url.path + "/") }
        guard !mine.isEmpty else { return self }
        var out = self
        out.bytes = max(0, bytes - mine.reduce(Int64(0)) { $0 + $1.bytes })
        out.inside = inside.map { $0.subtracting(mine) }.filter { $0.bytes >= Self.breakdown.minimumBytes }
            .sorted { $0.bytes > $1.bytes }
        return out
    }

    /// What's in it, for a list: through folders that hold one other folder and nothing else of size.
    public var biggestInside: [SpacePart] {
        var folder = self
        while folder.inside.count == 1, let only = folder.inside.first, !only.inside.isEmpty { folder = only }
        return folder.inside
    }

    /// "Steam 42 GB, Epic Games 18 GB": the biggest of these by name. Nil when none is big.
    public static func line(_ parts: [SpacePart], count: Int = 3) -> String? {
        let big = parts.prefix(count).filter { $0.bytes >= breakdown.minimumBytes }
        return big.isEmpty ? nil : big.map { "\($0.name) \($0.bytes.byteString)" }.joined(separator: ", ")
    }
}

/// Folder names the way a person would say them.
enum PartName {
    /// Folders whose own name says little.
    static let known = [
        "CoreSimulator": "iPhone simulators",
        "MobileSync": "iPhone backups",
        "DerivedData": "Xcode build files",
        "AssetsV2": "Voices, fonts and models",
        "MobileSoftwareUpdate": "macOS update",
        "AndroidStudioProjects": "Android projects",
        ".android": "Android emulators",
        ".npm": "npm",
        ".cache": "Tool caches",
        ".docker": "Docker",
        "homebrew": "Homebrew",
    ]

    /// "group.net.whatsapp.WhatsApp.shared" → "WhatsApp", "UBF8T346G9.Office" → "Office", "Xcode.app" → "Xcode".
    /// Only in a Library: a folder someone named themselves keeps its name.
    static func readable(_ url: URL) -> String {
        var name = url.lastPathComponent
        if let known = known[name] { return known }
        if let version = simulatorVersion(name) { return version }
        if UUID(uuidString: name) != nil {
            // Simulators, and iPhone apps on a Mac, live in folders with a code for a name.
            if let device = simulatorName(url) { return device }
            guard let app = containerOwner(url) else { return name }
            name = app
        }
        if isPackage(url) { return url.deletingPathExtension().lastPathComponent }
        guard isInLibrary(url), !name.hasPrefix("."), !name.contains(" ") else { return name }
        var parts = name.split(separator: ".").map(String.init)
        let noise: Set<String> = ["group", "shared", "com", "net", "org", "io", "app", "client", "desktop", "mac", "macos"]
        let isIdentifier = InstalledAppIndex.looksLikeBundleID(name) || parts.first == "group"
            || (parts.count > 1 && isTeam(parts[0]))
        guard isIdentifier else { return name }
        if let first = parts.first, isTeam(first) { parts.removeFirst() }
        if parts.first == "group" { parts.removeFirst() }
        if parts.count > 2, parts[0] == "com", parts[1] == "apple" { return capitalized(parts[2]) }
        let telling = parts.filter { !noise.contains($0.lowercased()) }
        return telling.last.map(capitalized) ?? name
    }

    /// What macOS keeps for a simulator's system: "com.apple.CoreSimulator.SimRuntime.iOS-26-2.23C54" → "iOS 26.2".
    private static func simulatorVersion(_ name: String) -> String? {
        let prefix = "com.apple.CoreSimulator.SimRuntime."
        guard name.hasPrefix(prefix), let id = name.dropFirst(prefix.count).split(separator: ".").first else { return nil }
        return CommandDetectors.runtimeName(String(id))
    }

    /// The simulator in ~/Library/Developer/CoreSimulator/Devices/<code>: "iPhone 17 Pro".
    private static func simulatorName(_ url: URL) -> String? {
        guard url.deletingLastPathComponent().lastPathComponent == "Devices" else { return nil }
        return plist(url.appendingPathComponent("device.plist"))?["name"] as? String
    }

    /// The app a container with a code for a name belongs to. macOS notes it in the folder.
    private static func containerOwner(_ url: URL) -> String? {
        guard ["Containers", "Group Containers"].contains(url.deletingLastPathComponent().lastPathComponent) else { return nil }
        return plist(url.appendingPathComponent(".com.apple.containermanagerd.metadata.plist"))?["MCMMetadataIdentifier"] as? String
    }

    private static func plist(_ url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    }

    private static func isInLibrary(_ url: URL) -> Bool { url.path.contains("/Library/") }

    private static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// Apple's ten-character team codes: "UBF8T346G9".
    private static func isTeam(_ s: String) -> Bool {
        s.count == 10 && s.allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber) }
    }

    /// The app this is, or that it belongs to. Nil when the name doesn't say.
    static func bundleID(of url: URL) -> String? {
        var name = url.lastPathComponent
        if name.hasSuffix(".app") { return UnusedApps.bundleID(of: url) }
        if UUID(uuidString: name) != nil, let app = containerOwner(url) { name = app }
        guard isInLibrary(url), !name.hasPrefix("."), InstalledAppIndex.looksLikeBundleID(name) else { return nil }
        var id = InstalledAppIndex.stripTeamPrefix(name)
        if id.hasPrefix("group.") { id = String(id.dropFirst("group.".count)) }
        if id.hasSuffix(".shared") { id = String(id.dropLast(".shared".count)) }
        return id
    }

    static func isPackage(_ url: URL) -> Bool {
        UnknownSpaceFinder.packageExtensions.contains(url.pathExtension.lowercased())
    }
}
