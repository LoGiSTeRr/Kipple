import Foundation

/// How careful the user needs to be before removing something.
public enum RiskLevel: String, Codable, Sendable, CaseIterable {
    /// Recreated automatically. One click moves it to the Trash.
    case safe
    /// Might matter to the user. They pick items before anything is moved.
    case review
    /// We never touch it. We explain how to fix it with Apple's own tools, or the tool that made it (`Culprit.hasOwnTool`).
    case guideOnly
}

/// What the Fix button does.
public enum FixKind: String, Codable, Sendable {
    /// Move the selected items to the Trash (undoable).
    case trash
    /// A built-in action with no files to trash (snapshots, Docker, simulators).
    /// Always needs an explicit confirmation sheet that says exactly what happens.
    case action
    /// Step-by-step instructions only.
    case guide
}

/// Built-in actions. Defined in code, never in JSON, so a downloaded catalog
/// can only pick from this fixed list and can never run arbitrary commands.
public enum FixAction: String, Codable, Sendable, CaseIterable {
    case emptyTrash
    case simctlDeleteUnavailable
    case simctlDeleteRuntimes
    case tmutilDeleteSnapshots
    case dockerPrune

    /// Cleans up inside the item and leaves it where it is: how much goes is only known afterwards, and what's
    /// there stays in the list. Never promise the item's full size for these.
    public var cleansInside: Bool { self == .dockerPrune }
}

/// How a culprit finds its items.
public enum DetectorKind: String, Codable, Sendable, CaseIterable {
    /// Expand `paths` (glob allowed in last component) and measure them.
    case paths
    /// Children of ~/Library/Caches, one per app, minus caches claimed by other culprits.
    case appCaches
    /// iPhone/iPad backups, labelled with device name and date from Info.plist.
    case iosBackups
    /// Folders named after a bundle ID that matches no installed app.
    case leftovers
    /// Cloud folders: measure downloaded vs cloud-only.
    case cloudStorage
    /// `simctl list devices unavailable`.
    case unavailableSimulators
    /// `simctl runtime list`.
    case simulatorRuntimes
    /// `tmutil listlocalsnapshots /`.
    case timeMachineSnapshots
    /// Rebuildable build output inside code projects anywhere in the home folder (node_modules, .next, Rust's
    /// target, Python virtual environments…), found by the project files next to it. Takes no `paths`.
    case projectBuildFiles
    /// Cache folders Electron and Chromium-based apps keep inside their Application Support folder
    /// (`paths`: where to look). Never anything else in those folders.
    case appSupportCaches
    /// Apps not opened for six months, by Spotlight's "last opened" date (`paths`: the Applications folders).
    case unusedApps

    /// Detectors that find their items by searching, anywhere below their roots: their `paths` say where to look,
    /// they don't claim those folders, and PathGuard allows only items that still pass the detector's own test.
    public var discoversItems: Bool {
        switch self {
        case .projectBuildFiles, .appSupportCaches, .unusedApps: true
        default: false
        }
    }
}

/// For `paths` detectors: is each matched path one item, or is each child one item?
public enum Itemize: String, Codable, Sendable {
    case whole
    case children
}

public enum CulpritCategory: String, Codable, Sendable, CaseIterable {
    case developer
    case caches
    case appData
    case backups
    case aiModels
    case games
    case cloud
    case leftovers
    case photosAndMessages
    case system
    /// Folders AI analysis explained. Made in code (AIFindings), never loaded from Culprits.json.
    case aiAnalysis

    public var displayName: String {
        switch self {
        case .developer: "Developer files"
        case .caches: "Caches & logs"
        case .appData: "App downloads & media"
        case .backups: "Backups"
        case .aiModels: "AI models"
        case .games: "Games"
        case .cloud: "Cloud copies"
        case .leftovers: "Leftovers & Trash"
        case .photosAndMessages: "Photos & Messages"
        case .system: "macOS extras"
        case .aiAnalysis: "Found by AI analysis"
        }
    }
}

/// A data-driven definition of one thing that fills up disks.
/// Loaded from Culprits.json (bundled, or a newer downloaded copy).
public struct Culprit: Codable, Sendable, Identifiable, Hashable {
    /// Things Kipple only explains and that aren't Apple's: uv's own command, Claude's own menu and the coding tools' own
    /// commands clean these.
    /// The labels then say "its own tool" instead of "Apple's tools".
    public static let ownToolIDs: Set<String> = ["uv-cache", "claude-vm", "ai-coding-chats"]
    public var hasOwnTool: Bool { Self.ownToolIDs.contains(id) }

    public var id: String
    public var name: String
    public var category: CulpritCategory
    /// SF Symbol name.
    public var symbol: String
    /// One line, shown in the list.
    public var summary: String
    /// Full plain-English explanation, shown in the detail sheet.
    public var explanation: String
    public var risk: RiskLevel
    public var fix: FixKind
    public var action: FixAction?
    public var detector: DetectorKind
    public var itemize: Itemize
    /// Paths to look at. `~` is the user's home. Glob (`*`) allowed in the last component only.
    public var paths: [String]
    /// Friendly names for specific paths, e.g. "~/.npm/_cacache": "npm".
    public var pathLabels: [String: String]
    /// Paths (glob allowed in last component) that are never items of this culprit.
    public var excludePaths: [String]
    /// Steps for guide-only culprits, and optional extra steps for others.
    public var guideSteps: [String]

    /// How to free this space by hand, for anyone (Free, or who'd rather do it themselves): the written steps,
    /// or, for a folder Kipple would move to the Trash, the same done in Finder.
    public var doItYourselfSteps: [String] {
        if !guideSteps.isEmpty { return guideSteps }
        guard fix == .trash, !paths.isEmpty else { return [] }
        return [
            "Click Show in Finder below. Finder opens with it selected.",
            itemize == .whole ? "Drag it to the Trash." : "Drag the ones you don't need to the Trash. Quit the app they belong to first.",
            "Empty the Trash: Control-click the Trash in the Dock and choose Empty Trash.",
        ]
    }
    /// Exactly what happens, for actions that can't be undone.
    public var confirmation: String?
    public var needsFullDiskAccess: Bool
    public var needsAdmin: Bool
    /// Shown before macOS asks for a password.
    public var adminReason: String?
    /// Hide the culprit when it's smaller than this.
    public var minimumBytes: Int64
    /// Notes on where/when this was verified.
    public var verification: String?

    public init(
        id: String,
        name: String,
        category: CulpritCategory = .caches,
        symbol: String = "folder",
        summary: String = "",
        explanation: String = "",
        risk: RiskLevel = .safe,
        fix: FixKind = .trash,
        action: FixAction? = nil,
        detector: DetectorKind = .paths,
        itemize: Itemize = .whole,
        paths: [String] = [],
        pathLabels: [String: String] = [:],
        excludePaths: [String] = [],
        guideSteps: [String] = [],
        confirmation: String? = nil,
        needsFullDiskAccess: Bool = false,
        needsAdmin: Bool = false,
        adminReason: String? = nil,
        minimumBytes: Int64 = 0,
        verification: String? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.symbol = symbol
        self.summary = summary
        self.explanation = explanation
        self.risk = risk
        self.fix = fix
        self.action = action
        self.detector = detector
        self.itemize = itemize
        self.paths = paths
        self.pathLabels = pathLabels
        self.excludePaths = excludePaths
        self.guideSteps = guideSteps
        self.confirmation = confirmation
        self.needsFullDiskAccess = needsFullDiskAccess
        self.needsAdmin = needsAdmin
        self.adminReason = adminReason
        self.minimumBytes = minimumBytes
        self.verification = verification
    }

    enum CodingKeys: String, CodingKey {
        case id, name, category, symbol, summary, explanation, risk, fix, action, detector, itemize
        case paths, pathLabels, excludePaths, guideSteps, confirmation
        case needsFullDiskAccess, needsAdmin, adminReason, minimumBytes, verification
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        category = try c.decode(CulpritCategory.self, forKey: .category)
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol) ?? "folder"
        summary = try c.decode(String.self, forKey: .summary)
        explanation = try c.decode(String.self, forKey: .explanation)
        risk = try c.decode(RiskLevel.self, forKey: .risk)
        fix = try c.decode(FixKind.self, forKey: .fix)
        action = try c.decodeIfPresent(FixAction.self, forKey: .action)
        detector = try c.decodeIfPresent(DetectorKind.self, forKey: .detector) ?? .paths
        itemize = try c.decodeIfPresent(Itemize.self, forKey: .itemize) ?? .whole
        paths = try c.decodeIfPresent([String].self, forKey: .paths) ?? []
        pathLabels = try c.decodeIfPresent([String: String].self, forKey: .pathLabels) ?? [:]
        excludePaths = try c.decodeIfPresent([String].self, forKey: .excludePaths) ?? []
        guideSteps = try c.decodeIfPresent([String].self, forKey: .guideSteps) ?? []
        confirmation = try c.decodeIfPresent(String.self, forKey: .confirmation)
        needsFullDiskAccess = try c.decodeIfPresent(Bool.self, forKey: .needsFullDiskAccess) ?? false
        needsAdmin = try c.decodeIfPresent(Bool.self, forKey: .needsAdmin) ?? false
        adminReason = try c.decodeIfPresent(String.self, forKey: .adminReason)
        minimumBytes = try c.decodeIfPresent(Int64.self, forKey: .minimumBytes) ?? 0
        verification = try c.decodeIfPresent(String.self, forKey: .verification)
    }

    /// True if the items of this culprit are the children of each matched path.
    public var itemsAreChildren: Bool {
        switch detector {
        case .appCaches, .iosBackups, .leftovers, .cloudStorage: true
        case .projectBuildFiles, .appSupportCaches, .unusedApps: true
        case .paths: itemize == .children
        case .unavailableSimulators, .simulatorRuntimes, .timeMachineSnapshots: false
        }
    }
}
