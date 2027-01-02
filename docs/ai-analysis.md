# AI analysis

Status: in development (branch `feature/ai-analysis`). This file is the contract between the app, KippleCore and the
license server. Change it first when the contract changes.

## Why

Kipple's catalog (Culprits.json) explains the space hogs it knows by name. Until 1.0.1, everything else ended up in one grey
"Everything else" pebble; now each folder has its name and size, and still nobody says what it's for. On a developer's or creator's Mac that is often the biggest part of the disk: a render
folder full of build bundles, a project's caches, an app's old versions. Plain rules can't name what they have
never seen. AI analysis looks at the big folders Kipple doesn't recognise and says, in plain English, what each
one is, whether it comes back by itself, and whether it's safe to remove.

## What the user sees

- **Part of the scan, after one yes** (from 1.0.1). On the welcome screen the main button is **Start with AI**, with
  what AI gets said right under it, and **Start without AI** beside it. Whoever already has Kipple is asked once, on a
  card under the jar (and once more with Pro, where more is sent and credits are used). Nothing goes out before that
  yes, and never before the scan is done. Without Pro it's the one free analysis; with Pro every later scan asks only
  about folders the last analysis hasn't heard of (`AIAnalysisRecord.newFolders`: new ones of 1 GB or more, groups that
  grew by that much, and folders made again under the same name at most once a day), always on Quick. No window opens by
  itself: a line under the title says what AI found, with a button to the answers. A later scan that can't reach AI says
  nothing and asks the next time. Cancel while it works is a no. `aiAnalysisFreeAgreed`, `aiAnalysisWithScan`.
- **One button on the Storage screen: "AI analysis"** (sparkles). It does everything: finds the big folders Kipple
  doesn't recognise, asks the AI about them, and shows the answers in the jar and the list like any other space hog.
- **One free analysis for every Mac without Pro** (always Quick, `POST /v1/ai/free`, no license key). The same
  button, without the lock and with "The first one is free" under it; a sheet of its own says what is sent. The real
  answers open, and when they're closed the buy window opens once, with the amount AI found. After that the button
  leads to Pro. The server counts it (a ledger per scrambled Mac ID, with a daily budget for all free analyses
  together); the app remembers it in `aiAnalysisFreeUsed`, and the server has the last word.
- **Then Pro, paid with AI credits.** Every Pro license includes **300 credits, once** (1 credit = $0.01 of
  Anthropic list price, so the owner's cost is capped at $3 per license; a family license gets 300 per seat).
  Two levels, picked next to the button: **Quick** (Claude Haiku 5.5, about 1 credit, the default) and **Deep**
  (Claude Opus 5.5, about 13 credits). The button shows the balance ("287 credits").
- **Out of credits:** a sheet offers three ways on: **buy 300 credits for $5** (in the app only, never on the
  landing page; a Whop checkout that emails a credits code, redeemed in the app or by a `kipple://` link),
  **use your own Anthropic API key** (kept in the Keychain, Kipple talks to Anthropic directly, no credits), or
  **carry on without AI** (every scan, the free "big folders Kipple doesn't recognise" list and cleaning stay free).
- Credits are charged for what an analysis really used (tokens × list price, rounded up, at least 1), never more
  than the estimate shown before it ran plus a small margin; a failed analysis costs nothing.
- **Off until the user says yes.** Without the yes above, the first press of the button opens a sheet that says exactly
  what is sent and asks. Settings › AI analysis turns it off again, or only the part that comes with every scan.
- **Results** show on the folders' own rows in "Kipple doesn't recognise these" (which then becomes "What AI said"),
  one list, every folder once. A click opens the details, which are two groups:
  - "Found by AI analysis" (review): folders the AI says are rebuildable or not needed. Nothing is pre-selected;
    the user ticks what goes, and it goes to the Trash with Put Back, like everything else Kipple removes.
  - "AI analysis: keep" (guide only): folders the AI says to keep, or isn't sure about. Explained, never removable
    from Kipple.
- **Nothing to analyze** (everything big is already explained): Kipple says so and no credits are used.
- **Failures cost nothing** (offline, server trouble, the AI declined).

## Privacy

- Sent when the user presses the button, or after a scan once they said yes to that: for up to 20 big folders, a short description: the path with the home
  folder shown as `~`, the user's name replaced by `<user>`, email addresses by `<email>` and phone numbers by
  `<number>` (in paths and file names), whether it is one folder
  or a group of similar folders (with the shared name pattern and how many), size, file and folder counts, the main
  file types (extension and share of the size), the newest and oldest change dates (day only), up to 8 file names
  from inside, which well-known project files sit in it or above it (`package.json`, `.git`, `*.xcodeproj` without
  the project's name…), and
  whether it is in cloud storage. Plus the license key, the same Mac hash the license check already sends, and the
  app version.
- Sent while AI analysis is turned on: about once a day, a credit balance check with the license key and the
  Mac hash only (no folder data), so the button can show the balance. Nothing at all while it's off.
- Never sent: file contents, anything from protected areas (Photos, Mail, Messages, Keychains…), folders of wallets,
  password managers, mail and messaging apps, folders the user left out, the hardware ID itself.
- Left out by the user: "Leave Out of AI Analysis" in a row's menu, kept on this Mac (`AILeftOut`). It covers the
  folder, everything in it and any folder that holds it, so the next scan can't bring it back one level higher or
  lower. "Include Again" in Settings › AI analysis undoes it.
- With credits, the license server passes the descriptions to Anthropic's API (Claude) and returns the answers. It
  stores only the license's credit ledger (credits used and bought, which credit codes were redeemed, how many
  analyses today, and the last 20 changes: when, Quick or Deep, how many credits). It
  never logs the descriptions or the answers.
- With the user's own API key, the descriptions go from the Mac straight to Anthropic under the user's own
  Anthropic account; Kipple's server isn't involved and the key never leaves the Mac except to Anthropic.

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
6. **Kipple looks inside every folder itself** (`FolderCheck`, on this Mac, names, sizes and dates only) before it's
   offered, and once more right before it goes to the Trash. The AI can't overrule it:
   - *Kept, whatever the AI says:* photo, music and video libraries, keys and password databases, browser profiles,
     mail archives, virtual machines, code projects that may exist only here (no server, commits that weren't
     uploaded, stashed work), folders that are at least half the user's own photos, videos, music or documents, and
     places where tools keep history and settings (`PersonalPlaces`: `~/.claude`, `~/.cursor`, `~/.config`…).
   - *Shown with a note, and left out of "Select all":* synced folders (iCloud, Dropbox, Google Drive, OneDrive,
     Syncthing…), a few files that look like the user's own, `.env` files, app sign-ins, code projects, changes in the
     last two days, and anything Kipple couldn't read completely.
   - A build tool's copies of files that are still in the project don't count as the user's own (`OriginalFiles`).
7. An answer belongs to one folder, not to its name: every folder's file number is remembered, and one that was made
   again or swapped is dropped, or refused at the last moment.
8. "Rebuildable" without saying how it comes back is treated as "not sure".
9. Wallets, password managers, mail apps and messengers (`PrivatePlaces`) are never described to the AI and never
   offered. The Storage list shows them with a lock.
10. A group is only made of folders that look alike inside (at least half of their names in common, or the same kinds of
    files). Others with the same first word are looked at one by one.
11. Sentences in an answer with a web address or a command that deletes or downloads something are dropped
    (`AIVerdict.withoutInstructions`): they could come from a file name, and deleting by hand skips the Trash.
12. When an answer leaves folders out, the earlier answer about the very same folder (same file number, at most 30 days
    old) still counts.

## Architecture

```
Storage screen button
  └─ AppModel.runAIAnalysis()
       1. scan (if none yet)
       2. UnknownSpaceFinder → [SpaceCandidate]          (KippleCore, local, read-only)
       3. DigestBuilder → [FolderDigest]                 (KippleCore, redacted metadata)
       4. AIAnalyzing.analyze → [AIVerdict] + credits   (license server, or Anthropic directly with own key)
       5. AIFindings.build → CulpritResults + culprits   (KippleCore, safety rules, FolderCheck on each folder)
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
  `minimumBytes`) and that look alike inside become one **group** candidate (`bundle-*`); other big children are
  candidates on their own; and what remains of the folder is not a candidate.
- Up to 20 candidates, biggest first, each at least `minimumBytes`. Cancellable; bounded concurrency like
  `DiskScanner`.

### Wire contract (app ↔ license server)

All endpoints live on the license server (`KippleLicenseServer`, https only), need a valid Pro key bound to this
Mac (except `/v1/ai/free`, and `/v1/ai/cancel` for a free analysis), and share the per-address rate limit. Amounts are whole credits (1 credit = $0.01 of Anthropic list price).

`POST /v1/ai/credits` `{ "key": "…", "machine": "<64 hex>" }`
→ `200 { "ok": true, "credits": Credits, "levels": [Level] }`

`POST /v1/ai/analyze` `{ "key", "machine", "appVersion": "1.1.0", "level": "quick" | "deep", "digests": [FolderDigest], "request": "<uuid>" }`
→ `200 { "ok": true, "verdicts": [Verdict], "missing": ["c4"], "credits": Credits, "charged": 1, "model": "claude-haiku-5-5" }`

`POST /v1/ai/free` `{ "machine", "appVersion", "digests": [FolderDigest], "request": "<uuid>" }`: no key, always Quick
→ `200 { "ok": true, "verdicts": [Verdict], "missing": ["c4"], "model": "claude-haiku-5-5" }`,
`402 free_used` (this Mac has had it), `429 slow_down` (also: today's budget for free analyses is used up),
`503 not_configured` (also: `AI_FREE_ANALYSES` is 0)

`POST /v1/ai/cancel` `{ "key", "machine", "request": "<the id sent with analyze>" }`
→ `200 { "ok": true, "returned": 0, "credits": Credits }`; without `key`, for a free analysis (comes back once)

`POST /v1/ai/redeem` `{ "key", "machine", "code": "<credits pack license key>" }`
→ `200 { "ok": true, "added": 300, "credits": Credits }`

Errors: `{ "ok": false, "reason": "…" }` with
`400 bad_request` (shape, unknown level, too many digests, body over 64 KB), `404 unknown_key`, `403 inactive`,
`403 not_this_mac` (the key isn't bound to this machine), `402 no_credits` (also returns `credits` and `levels`:
the balance is below this level's reservation), `404 unknown_code`, `409 code_used` (redeemed for another
license; redeeming again for the same license is a no-op 200 with `added: 0`), `429 slow_down` (also: more than
`AI_DAILY_LIMIT`, default 30, analyses for one license in a UTC day), `422 refused` (the AI declined; nothing
charged), `502 upstream` (Whop or Anthropic failed; nothing charged), `503 not_configured`.

```jsonc
// Credits
{ "included": 300, "purchased": 300, "spent": 13, "remaining": 587 }

// Level (what the app shows next to the button; estimate = typical charge, reserve = the most it can cost)
{ "id": "quick", "label": "Quick", "model": "claude-haiku-5-5", "estimate": 1, "reserve": 3 }
{ "id": "deep",  "label": "Deep",  "model": "claude-opus-5-5",  "estimate": 13, "reserve": 40 }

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
  "inCloud": false,
  "partial": true,                    // only when true: not everything in it could be looked at
  "holdsLibrary": true                // only when true: there's a photo, music or video library inside (never opened)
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
- Ledger: a Durable Object per license (`env.AI_LEDGER`, class `AILedger` in `ledger.js`), which handles one request
  at a time; no expiry. `included = AI_INCLUDED_CREDITS (default 300) × seats` (1 seat, or FAMILY_SEATS on a
  family plan). An analysis **holds** its level's `reserve` before Claude is asked, then settles to the
  real charge, or lets go on any failure or refusal. A hold lets go by itself after 5 minutes. When the app never got
  an answer (cancelled, offline, asleep), it calls `/v1/ai/cancel` with the `request` id it made up: the hold goes at
  once, or a price already paid is given back (at most 3 times in the last 20 changes). Real charge = ceil(cost in
  cents) from `message.usage` (input, output, cache write, cache read tokens) × the answering model's list price
  (`message.model`, which can be the refusal-fallback model; an unknown model is priced as the most expensive known
  one), at least 1, never above `reserve`.
- Levels: `quick` → `AI_QUICK_MODEL` (default `claude-haiku-5-5`, effort `AI_QUICK_EFFORT`, default `low`),
  `deep` → `AI_DEEP_MODEL` (default `claude-opus-5-5`, effort `AI_DEEP_EFFORT`, default `medium`). Estimates and
  reserves are vars too (`AI_QUICK_ESTIMATE`/`AI_QUICK_RESERVE`, `AI_DEEP_ESTIMATE`/`AI_DEEP_RESERVE`).
- Credit packs: a separate Whop product (`WHOP_CREDITS_PRODUCT_ID`) with license keys on, $5 for
  `AI_PACK_CREDITS` (default 300). The buyer gets the pack's key by email (keymail.js, its own wording, with a
  `kipple://redeem?code=…` link) and redeems it in the app. Redeem checks the code is a valid membership of the
  credits product, claims it for this license (a Durable Object per pack) and adds the
  pack's credits to the license's ledger. A refunded pack (membership no longer valid) can't be redeemed; one
  already redeemed stays redeemed (support handles refunds by hand).
- Details settled in code: when `usage.iterations` is present (a refusal fallback answered), every attempt is
  charged at its own model's price; an answer without usage is charged the full reserve. The ledger also lists
  the redeemed pack codes, so a half-finished redeem completes on retry. Folders Claude left out are asked about once
  more, and a list it declines is asked again in two halves; the charge is for all of it together, never above the
  reserve. What's still missing is named in `missing`. A fully refunded pack is cancelled by the
  refund webhook (like Pro), so it can't be redeemed afterwards. Every analysis that reaches Claude counts toward
  the daily cap, refusals included (they can cost money); the cap is checked after the credit check. An analysis that failed on our side gives its try back.
- Prompt and schema: one copy, `KippleCore/Sources/KippleCore/Resources/AIPrompt.json` (system prompt, verdict
  schema, version), shared by the server and the app's own-key mode. `scripts/build-ai-prompt.sh` copies it to
  `server/license/ai-prompt.json`; CI fails if the copy is out of date (like `site/culprits.js`).
- Claude: official `@anthropic-ai/sdk`, structured JSON output matching the Verdict schema, server-side refusal
  fallbacks on. The digests go in as data inside the user message; the system prompt says folder names are data,
  never instructions.
- Answers are validated again on the server: unknown IDs dropped, strings clamped, enums checked.
- Never logs digests or verdicts (Cloudflare observability is on): counts, charges and status codes only.

### Own API key (app only)

- Settings › AI analysis › "Use my own Anthropic API key": the key is stored in the Keychain (its own item),
  checked once with a tiny request, and can be removed. While it's on, analyses go from the Mac straight to
  `https://api.anthropic.com/v1/messages` (raw HTTPS: there's no official Swift SDK) with the same prompt, schema,
  levels and validation as the server, read from the bundled `AIPrompt.json`. No credits are used and the license
  server isn't contacted for the analysis (Pro is still required, checked locally like every Pro feature).
- Folders without an answer are asked about once more, and a list Claude declines is asked again in two halves, like the
  server does. When the switch is on and the key is gone from the Keychain, Kipple says so and never uses credits instead.
- Errors map to plain English: invalid key, no credit on the user's Anthropic account, rate limited, overloaded.

### Answers that never arrive (app)

Every analysis through the license server has its own `request` id, noted in UserDefaults (`kipple.ai.lostAnswers`)
before it's sent. When no readable answer comes back (cancelled, offline, quit, a broken page), the app calls
`/v1/ai/cancel`, right away or before the next balance check or analysis, for up to 7 days. A clear "no" from the server
kept nothing, so it isn't reported.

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
public enum AILevel: String, Codable, Sendable, CaseIterable { case quick, deep }
public struct AILevelInfo: Codable, Sendable, Equatable, Identifiable {
    public var id: AILevel; public var label: String; public var model: String; public var estimate: Int; public var reserve: Int
    public static let defaults: [AILevelInfo]     // quick ≈1 (reserve 3), deep ≈13 (reserve 40), used until the server answers
}
public struct AICredits: Codable, Sendable, Equatable {
    public var included, purchased, spent, remaining: Int
}
public struct AIAnalysisOutcome: Sendable, Equatable {
    public var verdicts: [AIVerdict]; public var credits: AICredits?   // nil in own-key mode
    public var charged: Int; public var model: String
}
public enum AIAnalysisError: LocalizedError, Sendable, Equatable {
    case notPro, notConfigured, unknownKey, inactive, notThisMac, noCredits(AICredits), refused,
         network, server, nothingToAnalyze, tooBusy,
         unknownCode, codeUsed,                                 // redeeming a credits pack
         ownKeyInvalid, ownKeyNoBalance, ownKeyRateLimited      // own Anthropic key
}
public protocol AIAnalyzing: Sendable {
    func status(key: String, machine: String) async throws -> (credits: AICredits?, levels: [AILevelInfo])
    func analyze(key: String, machine: String, level: AILevel, digests: [FolderDigest]) async throws -> AIAnalysisOutcome
}
public actor AIAnalysisClient: AIAnalyzing {          // credits, through the license server
    public init(endpoint: URL, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150), appVersion: String = "")
    public func redeem(key: String, machine: String, code: String) async throws -> (added: Int, credits: AICredits)
}
public actor OwnKeyAnalyzer: AIAnalyzing {            // straight to Anthropic with the user's key
    public init(apiKey: String, transport: any LicenseTransport = URLSessionLicenseTransport(timeout: 150))
    public func check() async throws                   // one tiny request: is the key usable?
}
public struct AIPrompt: Codable, Sendable {           // Resources/AIPrompt.json, shared with the server
    public var version: Int; public var system: String; public var schema: JSONValue   // the verdicts JSON schema
    public static let bundled: AIPrompt
    public static func userMessage(digests: [FolderDigest], today: Date) -> String   // same text as the server's
}
public struct OwnAPIKeyStore: Sendable {              // Keychain item "app.kipple.anthropic-key"
    public func load() -> String?; @discardableResult public func save(_ key: String?) -> Bool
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

1. `cd server/license && npm ci` (the Worker has one dependency, `@anthropic-ai/sdk`).
2. `npx wrangler secret put ANTHROPIC_API_KEY` (an Anthropic API key from console.anthropic.com). Set a monthly
   spend limit on that Anthropic account as a backstop.
3. Whop: a second product "Kipple AI credits" with license keys on and one $5 plan; put its product ID in
   `wrangler.toml` › `WHOP_CREDITS_PRODUCT_ID`, and its checkout link in `Kipple/Info.plist` ›
   `KippleCreditsPurchaseURL` (not linked from the website). Both are set since Dec 28, 2026. The existing
   `membership.activated` webhook sends the pack's code by email. An order of several packs gives one code that adds
   them all: `packs.js` counts what was paid for and not refunded.
4. Optional `[vars]`: `AI_INCLUDED_CREDITS` (300), `AI_PACK_CREDITS` (300), `AI_DAILY_LIMIT` (30), the level
   models, efforts, estimates and reserves (see Server above).
5. `npm run deploy`. Without `ANTHROPIC_API_KEY` the AI endpoints answer `not_configured` and the app explains that
   AI analysis isn't available yet (own-key mode still works); licenses work as before.
6. Accuracy check before launch: `ANTHROPIC_API_KEY=… node server/license/ai-eval.mjs [quick|deep]` runs the real
   model on the labelled folder set in `server/license/ai-eval-cases.json`, prints the real token use and credit
   charge per run, and fails if any folder that must be kept is called removable.
   The big set: `node --env-file=<key file> eval-500/run.mjs quick|deep` in `server/license` asks about 500 labelled
   folders (284 of them must be kept). Dec 28, 2026, prompt version 3: Deep 485 as labelled, 11 more careful, 4 another
   harmless word, 0 dangerous; Quick, two runs, 455 and 459 as labelled, 0 dangerous. The labels were written by an AI and
   the prompt was tuned on this set with Quick, so new kinds of folders can still go wrong now and then.

## Cost (Anthropic list prices, December 2026)

One analysis is about 8,000 input and 5,000 output tokens (thinking included): about 13 credits ($0.13) on Deep
(Claude Opus 5.5) and about 1 credit ($0.003, rounded up) on Quick (Claude Haiku 5.5). The included 300 credits
cap the owner's cost at $3 per license (×seats on family). A $5 pack sells 300 credits ($3 of list price), leaving
room for Whop's fee and taxes. Own-key analyses cost the owner nothing.
