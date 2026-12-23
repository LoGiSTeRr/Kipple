import Foundation

/// The whole culprit list, as stored in Culprits.json.
public struct CulpritCatalog: Codable, Sendable {
    public var schemaVersion: Int
    /// Monotonic version, e.g. 2026120901. A downloaded catalog is only used if it's at least as new as the bundled one.
    public var catalogVersion: Int
    public var culprits: [Culprit]

    public init(schemaVersion: Int, catalogVersion: Int, culprits: [Culprit]) {
        self.schemaVersion = schemaVersion
        self.catalogVersion = catalogVersion
        self.culprits = culprits
    }

    enum CodingKeys: String, CodingKey { case schemaVersion, catalogVersion, culprits }

    /// Culprits that fail to decode (e.g. a newer detector this build doesn't know) are skipped,
    /// so a newer catalog never breaks an older app.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        catalogVersion = try c.decode(Int.self, forKey: .catalogVersion)
        let lossy = try c.decode([Lossy<Culprit>].self, forKey: .culprits)
        culprits = lossy.compactMap(\.value)
    }

    public func culprit(id: String) -> Culprit? { culprits.first { $0.id == id } }
}

struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: any Decoder) throws {
        value = try? T(from: decoder)
    }
}

public enum CatalogSource: String, Sendable, Equatable {
    case bundled
    case downloaded
}

public struct LoadedCatalog: Sendable {
    public var catalog: CulpritCatalog
    public var source: CatalogSource
}

public enum CatalogError: Error, LocalizedError, Equatable {
    case missingBundledResource
    case unsupportedSchema(Int)
    case empty
    case duplicateID(String)
    case invalid(id: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case .missingBundledResource: "The built-in list of space hogs is missing from the app."
        case .unsupportedSchema(let v): "Culprit list format \(v) isn't supported by this version."
        case .empty: "The culprit list is empty."
        case .duplicateID(let id): "Two culprits share the id \"\(id)\"."
        case .invalid(let id, let reason): "Culprit \"\(id)\" is invalid: \(reason)"
        }
    }
}

public enum CatalogLoader {
    public static let supportedSchemaVersion = 1

    /// The Culprits.json bundled with the app.
    public static func bundledData() throws -> Data {
        guard let url = Bundle.module.url(forResource: "Culprits", withExtension: "json") else {
            throw CatalogError.missingBundledResource
        }
        return try Data(contentsOf: url)
    }

    /// Decode and validate.
    public static func decode(_ data: Data) throws -> CulpritCatalog {
        let catalog = try JSONDecoder().decode(CulpritCatalog.self, from: data)
        try validate(catalog)
        return catalog
    }

    /// Prefer the downloaded catalog if it's valid, supported and not older than the bundled one.
    /// Otherwise fall back to the bundled catalog.
    public static func load(bundledData: Data, downloadedFile: URL?) throws -> LoadedCatalog {
        let bundled = try decode(bundledData)
        if let downloadedFile,
           let data = try? Data(contentsOf: downloadedFile),
           let downloaded = try? decode(data),
           downloaded.catalogVersion >= bundled.catalogVersion {
            return LoadedCatalog(catalog: downloaded, source: .downloaded)
        }
        return LoadedCatalog(catalog: bundled, source: .bundled)
    }

    /// The catalog inside the signed app, and nothing else. A Culprits.json lying in Application Support used to
    /// win over it: nothing legitimate writes that file, and an unsigned list of what's "safe to clean" (with the
    /// user's password for admin items) is exactly what an attacker would plant. Catalog updates ship as app updates.
    public static func loadDefault() throws -> LoadedCatalog {
        try load(bundledData: bundledData(), downloadedFile: nil)
    }

    public static func validate(_ catalog: CulpritCatalog) throws {
        guard catalog.schemaVersion == supportedSchemaVersion else {
            throw CatalogError.unsupportedSchema(catalog.schemaVersion)
        }
        guard !catalog.culprits.isEmpty else { throw CatalogError.empty }
        var seen = Set<String>()
        for c in catalog.culprits {
            guard seen.insert(c.id).inserted else { throw CatalogError.duplicateID(c.id) }
            func bad(_ reason: String) -> CatalogError { .invalid(id: c.id, reason: reason) }

            if c.name.isEmpty || c.summary.isEmpty { throw bad("name and summary are required") }
            // AI analysis makes its own culprits in code; a catalog can't pose as one (or borrow its ids).
            if c.category == .aiAnalysis { throw bad("the aiAnalysis category is reserved for AI analysis") }
            if c.id == AIFindings.reviewCulpritID || c.id == AIFindings.keepCulpritID {
                throw bad("this id is reserved for AI analysis")
            }
            switch c.fix {
            case .guide:
                if c.risk != .guideOnly { throw bad("guide fixes must have risk guideOnly") }
                if c.guideSteps.isEmpty { throw bad("guide fixes need guideSteps") }
            case .action:
                if c.action == nil { throw bad("action fixes need an action") }
                if (c.confirmation ?? "").isEmpty { throw bad("action fixes need a confirmation text") }
            case .trash:
                if c.risk == .guideOnly { throw bad("guideOnly culprits can't be trashed") }
            }
            if c.risk == .guideOnly && c.fix != .guide { throw bad("guideOnly culprits must use the guide fix") }
            if c.needsAdmin && (c.adminReason ?? "").isEmpty { throw bad("needsAdmin requires adminReason") }

            for p in c.paths + c.excludePaths {
                guard p.hasPrefix("/") || p.hasPrefix("~/") else { throw bad("path must be absolute or start with ~/: \(p)") }
                let comps = p.split(separator: "/").map(String.init)
                if comps.contains("..") || comps.contains(".") { throw bad("path can't contain . or ..: \(p)") }
                if comps.dropLast().contains(where: PathPattern.hasGlob) { throw bad("glob only allowed in the last component: \(p)") }
            }
            let pathDetectors: [DetectorKind] = [.paths, .appCaches, .iosBackups, .leftovers, .cloudStorage,
                                                 .appSupportCaches, .unusedApps]
            if pathDetectors.contains(c.detector) && c.paths.isEmpty {
                throw bad("this detector needs paths")
            }
            switch c.detector {
            case .projectBuildFiles:
                // It searches the home folder itself; a path here would claim (and hide) whole folders.
                if !c.paths.isEmpty { throw bad("projectBuildFiles searches the home folder and takes no paths") }
                // Removing build output means a reinstall or a rebuild: the user always picks.
                if c.risk != .review || c.fix != .trash { throw bad("projectBuildFiles must be review + trash") }
            case .unusedApps:
                // Apps are never one-click, and only ever looked for in the Applications folders.
                if c.risk != .review || c.fix != .trash { throw bad("unusedApps must be review + trash") }
                if let other = c.paths.first(where: { $0 != "/Applications" && $0 != "~/Applications" }) {
                    throw bad("unusedApps only looks in /Applications and ~/Applications: \(other)")
                }
            case .appSupportCaches:
                if c.fix != .trash { throw bad("appSupportCaches must use the trash fix") }
            default:
                break
            }
            if c.fix == .trash {
                // Defense in depth: a catalog may never point a trash fix into a protected area.
                for p in PathGuard.allowedPatterns(for: c) where PathGuard.isPatternProtected(p) {
                    throw bad("trash fix points into a protected location: \(p)")
                }
            }
        }
    }
}

/// Downloads a newer Culprits.json from the website. Only used if a catalog URL is configured.
public struct RemoteCatalogUpdater: Sendable {
    public let remoteURL: URL
    public let destination: URL

    public init(remoteURL: URL, destination: URL = AppPaths.downloadedCatalog) {
        self.remoteURL = remoteURL
        self.destination = destination
    }

    @discardableResult
    public func refresh(session: URLSession = .shared) async throws -> CulpritCatalog {
        let (data, response) = try await session.data(from: remoteURL)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let catalog = try CatalogLoader.decode(data)
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: destination, options: .atomic)
        return catalog
    }
}

public enum AppPaths {
    public static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Kipple", isDirectory: true)
    }
    public static var downloadedCatalog: URL { supportDirectory.appendingPathComponent("Culprits.json") }
    public static var removalLog: URL { supportDirectory.appendingPathComponent("RemovalLog.json") }
    public static var growthHistory: URL { supportDirectory.appendingPathComponent("GrowthHistory.json") }
}
