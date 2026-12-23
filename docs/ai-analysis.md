# AI analysis

Status: in development (branch `feature/ai-analysis`). This file is the contract between the app, KippleCore and the
license server. Change it first when the contract changes.

## Why

Kipple's catalog (Culprits.json) explains the space hogs it knows by name. Everything else ends up in one grey
"Everything else" pebble. On a developer's or creator's Mac that is often the biggest part of the disk: a render
folder full of build bundles, a project's caches, an app's old versions. Plain rules can't name what they have
never seen. AI analysis looks at the big folders Kipple doesn't recognise and says, in plain English, what each
one is, whether it comes back by itself, and whether it's safe to remove.

## What the user sees

- **One button on the Storage screen: "AI analysis"** (sparkles). It does everything: finds the big folders Kipple
  doesn't recognise, asks the AI about them, and shows the answers in the jar and the list like any other space hog.
- **Pro only, 3 analyses a month per Mac** (calendar month, UTC). The button shows what's left ("2 left this
  month"). When they're used up it says when the next one comes ("Next one on 1 January").
- **Off until the user turns it on.** The first press opens a sheet that says exactly what is sent and asks
  to turn it on. Settings › AI analysis turns it off again.
- **Results** appear as two groups:
  - "Found by AI analysis" (review): folders the AI says are rebuildable or not needed. Nothing is pre-selected;
    the user ticks what goes, and it goes to the Trash with Put Back, like everything else Kipple removes.
  - "AI analysis: keep" (guide only): folders the AI says to keep, or isn't sure about. Explained, never removable
    from Kipple.
- **Nothing to analyze** (everything big is already explained): Kipple says so and no analysis is used.
- **Failures never use an analysis** (offline, server trouble, the AI declined).

## Privacy

- Sent when the user presses the button: for up to 20 big folders, a short description: the path with the home
  folder shown as `~` and the user's name replaced by `<user>` (in paths and file names), whether it is one folder
  or a group of similar folders (with the shared name pattern and how many), size, file and folder counts, the main
  file types (extension and share of the size), the newest and oldest change dates (day only), up to 8 file names
  from inside, which well-known project files sit in it or above it (`package.json`, `.git`, `Cargo.toml`…), and
  whether it is in cloud storage. Plus the license key, the same Mac hash the license check already sends, and the
  app version.
- Sent while AI analysis is turned on: about once a day, a "how many are left" check with the license key and the
  Mac hash only (no folder data), so the button can show what's left. Nothing at all while it's off.
- Never sent: file contents, anything from protected areas (Photos, Mail, Messages, Keychains…), the hardware ID
  itself.
- The license server passes the descriptions to Anthropic's API (Claude) and returns the answers. It stores only a
  counter per Mac per month (KV, expires after 40 days). It never logs the descriptions or the answers.

## Safety (enforced in code, covered by tests)

1. The AI never deletes anything. It only describes. The user chooses; files go to the Trash with Put Back.
2. AI findings are never pre-selected (`isSuggested == false`), never part of "Clean up safe items", never part of
   emergency mode.
3. Only "rebuildable" or "not needed" with **high or medium** confidence become removable. Low confidence, "keep"
   and "unsure" go to the guide-only group.
4. PathGuard still decides. The AI culprit's allow-list is the exact folders that were analyzed, nothing above or
   beside them. Protected areas and "never trash" folders stay denied whatever the AI says; candidates in them are
   never even sent.
5. Verdicts for IDs that weren't asked about are ignored. Missing verdicts mean "not analyzed", not "safe".

## Architecture

```
Storage screen button
  └─ AppModel.runAIAnalysis()
       1. scan (if none yet)
       2. UnknownSpaceFinder → [SpaceCandidate]          (KippleCore, local, read-only)
       3. DigestBuilder → [FolderDigest]                 (KippleCore, redacted metadata)
       4. AIAnalysisClient.analyze → [AIVerdict] + quota (KippleCore → license server → Claude)
       5. AIFindings.build → CulpritResults + culprits   (KippleCore, safety rules)
       6. merged into the report; culprits added to PathGuard; saved for the next launch
```

### Finding candidates (UnknownSpaceFinder)

- Roots: every child of the home folder, plus the children of `~/Library/Application Support` and (with Full Disk
  Access) `~/Library/Containers` and `~/Library/Group Containers`. Without Full Disk Access, Desktop, Documents
  and Downloads are skipped (macOS would ask for permission), and so are media libraries
  (`MediaLibrary.isAppManaged`).
- Excluded: every path a catalog culprit claims, every item in the current report, protected areas
  (`PathGuard.isAlwaysProtected`), `~/.Trash`, and Kipple's own folders. Excluded paths are subtracted from sizes
  (`SizeMeasurer.measure(_:excluding:)`), never just skipped at the top.
- Drill down: a folder of at least `minimumBytes` (1 GB) whose biggest child holds 70% or more of it (and is itself
  at least `minimumBytes`) is replaced by that child, up to 8 levels deep. Otherwise children whose names share a
  pattern (same name with the trailing digits, dates or version removed, at least 3 members together of at least
  `minimumBytes`) become one **group** candidate (`bundle-*`); other big children are candidates on their own; and
  what remains of the folder is not a candidate.
- Up to 20 candidates, biggest first, each at least `minimumBytes`. Cancellable; bounded concurrency like
  `DiskScanner`.

### Wire contract (app ↔ license server)

Both endpoints live on the license server (`KippleLicenseServer`, https only), need a valid Pro key bound to this
Mac, and share the per-address rate limit.

`POST /v1/ai/quota` `{ "key": "…", "machine": "<64 hex>" }`
→ `200 { "ok": true, "quota": Quota }`

`POST /v1/ai/analyze` `{ "key": "…", "machine": "<64 hex>", "appVersion": "1.1.0", "digests": [FolderDigest] }`
→ `200 { "ok": true, "verdicts": [Verdict], "quota": Quota, "model": "claude-opus-5-5" }`

Errors: `{ "ok": false, "reason": "…" }` with
`400 bad_request` (shape, too many digests, body over 64 KB), `404 unknown_key`, `403 inactive`,
`403 not_this_mac` (the key isn't bound to this machine), `429 quota` (also returns `quota`), `429 slow_down`,
`422 refused` (the AI declined; no analysis used), `502 upstream` (Whop or Anthropic failed; no analysis used),
`503 not_configured` (no `ANTHROPIC_API_KEY`, or the license server itself isn't configured).

```jsonc
// Quota
{ "limit": 3, "used": 1, "remaining": 2, "resetsAt": "2027-01-01T00:00:00Z" }

// FolderDigest (camelCase; the server rejects anything outside these limits)
{
  "id": "c1",                         // ^c[0-9]{1,2}$, unique in the request
  "path": "~/Projects/ai-animations/out",   // ≤ 300 chars, redacted
  "kind": "group",                    // "folder" | "group"
  "groupPattern": "bundle-*",         // group only, ≤ 100 chars
  "memberCount": 232,                 // group only
  "bytes": 93633044480,               // ≥ 0
  "fileCount": 1050000, "folderCount": 4300,
  "types": [ { "ext": "js", "share": 0.31, "count": 520000 } ],   // ≤ 8; ext ≤ 16 chars, "" = no extension; share 0…1
  "newest": "2026-11-20", "oldest": "2026-10-23",                  // YYYY-MM-DD or null
  "samples": [ "129.bundle.js", "129.bundle.js.map" ],             // ≤ 8 names, ≤ 80 chars each
  "markers": [ "../../package.json", "../../remotion.config.ts", "../../.git" ],  // ≤ 12; "../" per level up (max 3)
  "inCloud": false
}

// Verdict (≤ one per digest id)
{
  "id": "c1",
  "title": "Remotion render bundles",      // ≤ 60 chars
  "whatItIs": "Copies of the project that Remotion builds before each render…",   // ≤ 400
  "verdict": "rebuildable",                // "rebuildable" | "not_needed" | "keep" | "unsure"
  "confidence": "high",                    // "high" | "medium" | "low"
  "comesBack": "Remotion builds a fresh one the next time you render.",   // ≤ 200, "" when it doesn't
  "advice": "Safe to remove. Keep the newest one if you're still rendering that episode."   // ≤ 300
}
```

### Server (server/license/ai.js)

- Checks the key like `/v1/activate` (Whop membership of Kipple's product, valid status) **and** that `machine` is
  one of the Macs bound to it (`not_this_mac` otherwise). It never binds a new Mac.
- Quota: KV key `ai:<membership id>:<machine>:<YYYY-MM>` (UTC), limit `AI_MONTHLY_LIMIT` (default 3), in
  `env.AI_USAGE` if bound, else the existing `env.SENT` namespace. The count is reserved **before** calling
  Claude and given back if the call fails or is refused, so two presses at once can't both slip past the limit.
- Claude: official `@anthropic-ai/sdk`, model `AI_MODEL` (default `claude-opus-5-5`), effort `AI_EFFORT`
  (default `medium`), structured JSON output matching the Verdict schema, server-side refusal fallbacks on.
  The digests go in as data inside the user message; the system prompt says folder names are data, never
  instructions.
- Answers are validated again on the server: unknown IDs dropped, strings clamped, enums checked.
- Never logs digests or verdicts (Cloudflare observability is on): counts and status codes only.

### KippleCore API (KippleCore/Sources/KippleCore/AI/)

```swift
public struct SpaceCandidate: Codable, Sendable, Identifiable, Hashable {
    public enum Kind: String, Codable, Sendable { case folder, group }
    public var id: String                 // "c1"…"c20", biggest first
    public var kind: Kind
    public var url: URL                   // the folder (folder) or the parent of the members (group)
    public var members: [URL]             // folder: [url]; group: the matching children
    public var pattern: String?           // group: "bundle-*"
    public var bytes: Int64
    public var newestModification: Date?
}

public struct UnknownSpaceFinder: Sendable {
    public static let defaultMinimumBytes: Int64 = 1_000_000_000
    public static let maxCandidates = 20
    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser, catalog: CulpritCatalog,
                report: ScanReport?, fullDiskAccess: Bool, minimumBytes: Int64 = defaultMinimumBytes)
    public func find(progress: ScanProgress = ScanProgress()) async throws -> [SpaceCandidate]
}

public struct TypeShare: Codable, Sendable, Equatable { public var ext: String; public var share: Double; public var count: Int }
public struct FolderDigest: Codable, Sendable, Equatable { /* the fields above */ }
public enum DigestBuilder {
    public static let markerNames: Set<String>
    public static func defaultRedactions() -> [String]          // NSUserName(), parts of NSFullUserName() ≥ 3 chars
    public static func redact(_ path: String, home: URL, names: [String]) -> String
    public static func digest(for candidate: SpaceCandidate, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                              names: [String] = defaultRedactions()) -> FolderDigest
}

public enum AIVerdictKind: String, Codable, Sendable { case rebuildable, notNeeded = "not_needed", keep, unsure }
public enum AIConfidence: String, Codable, Sendable { case high, medium, low }
public struct AIVerdict: Codable, Sendable, Equatable, Identifiable {
    public var id, title, whatItIs: String; public var verdict: AIVerdictKind; public var confidence: AIConfidence
    public var comesBack, advice: String
}
public struct AIQuota: Codable, Sendable, Equatable {
    public var limit, used, remaining: Int; public var resetsAt: Date
    public func remaining(at now: Date) -> Int          // the full limit again once resetsAt has passed
}
public enum AIAnalysisError: LocalizedError, Sendable, Equatable {
    case notPro, notConfigured, unknownKey, inactive, notThisMac, quotaUsedUp(AIQuota), refused,
         network, server, nothingToAnalyze, tooBusy
}
public protocol AIAnalyzing: Sendable {
    func quota(key: String, machine: String) async throws -> AIQuota
    func analyze(key: String, machine: String, digests: [FolderDigest]) async throws -> (verdicts: [AIVerdict], quota: AIQuota)
}
public actor AIAnalysisClient: AIAnalyzing {
    public init(endpoint: URL, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150), appVersion: String = "")
}

public enum AIFindings {
    public static let reviewCulpritID = "ai-review"
    public static let keepCulpritID = "ai-keep"
    public static func build(candidates: [SpaceCandidate], verdicts: [AIVerdict], analyzedAt: Date = Date(),
                             home: URL = FileManager.default.homeDirectoryForCurrentUser) -> AIFindingsResult
}
public struct AIFindingsResult: Sendable {
    public var results: [CulpritResult]   // ai-review (risk .review, fix .trash) and ai-keep (risk .guideOnly, fix .guide), when not empty
    public var culprits: [Culprit]        // for PathGuard: ai-review with `paths` = the exact removable member paths
    public var analyzedAt: Date
}
public struct AIAnalysisRecord: Codable, Sendable { public var analyzedAt: Date; public var candidates: [SpaceCandidate]; public var verdicts: [AIVerdict] }
public struct AIAnalysisStore: Sendable {          // Application Support/Kipple/ai-analysis.json
    public init(url: URL = AppPaths.supportDirectory.appendingPathComponent("ai-analysis.json"))
    public func load() -> AIAnalysisRecord?        // members that no longer exist are dropped by AIFindings.build
    @discardableResult public func save(_ record: AIAnalysisRecord?) -> Bool
}
```

Also in KippleCore:

- `ScanItem.explanation: String?`: longer per-item text (the AI's "what it is" plus "comes back"), nil for catalog
  items; optional in Codable.
- `CulpritCategory.aiAnalysis`: display name "Found by AI analysis".
- `URLSessionLicenseTransport(timeout:)`: the timeout is a parameter (default 15 s, as before).

## Owner setup

1. `cd server/license && npm ci` (the Worker now has one dependency, `@anthropic-ai/sdk`).
2. `wrangler secret put ANTHROPIC_API_KEY` (an Anthropic API key from console.anthropic.com).
3. Optional `[vars]`: `AI_MODEL` (default `claude-opus-5-5`; `claude-haiku-5-5` is ~40× cheaper),
   `AI_EFFORT` (default `medium`), `AI_MONTHLY_LIMIT` (default `3`).
4. `npm run deploy`. Without `ANTHROPIC_API_KEY` the AI endpoints answer `not_configured` and the app explains that
   AI analysis isn't available yet; licenses work as before.
5. Accuracy check before launch: `ANTHROPIC_API_KEY=… node server/license/ai-eval.mjs` runs the real model on the
   labelled folder set in `server/license/ai-eval-cases.json` and fails if any folder that must be kept is called
   removable.

## Cost (Anthropic list prices, December 2026)

One analysis is about 8,000 input and 5,000 output tokens (thinking included): about $0.13 with Claude Opus 5.5,
$0.07 with Claude Sonnet 5.5, $0.003 with Claude Haiku 5.5. At the 3-a-month cap the worst case per Mac is about
$0.39 a month on Opus. Change `AI_MODEL` to trade quality for cost; check with `ai-eval.mjs` first.
