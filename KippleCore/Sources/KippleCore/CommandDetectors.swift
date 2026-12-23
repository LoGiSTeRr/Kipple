import Foundation

/// Detectors that ask macOS tools instead of reading folders.
enum CommandDetectors {
    static func resolve(_ culprit: Culprit, env: ScanEnvironment) async -> DiskScanner.Resolved {
        switch culprit.detector {
        case .unavailableSimulators: return await unavailableSimulators(culprit, env: env)
        case .simulatorRuntimes: return await simulatorRuntimes(culprit, env: env)
        case .timeMachineSnapshots: return await snapshots(culprit, env: env)
        default: return DiskScanner.Resolved(result: CulpritResult(culprit: culprit, status: .empty))
        }
    }

    // MARK: Simulators

    static func unavailableSimulators(_ culprit: Culprit, env: ScanEnvironment) async -> DiskScanner.Resolved {
        guard let simctl = await DeveloperTools.simctlPath(runner: env.commandRunner) else {
            return .init(result: CulpritResult(culprit: culprit, status: .empty))
        }
        guard let out = try? await env.commandRunner.run(simctl, ["list", "devices", "unavailable", "-j"]),
              out.succeeded, let devices = parseDevices(out.stdout) else {
            return .init(result: CulpritResult(culprit: culprit, status: .unavailable("Xcode couldn't list simulators.")))
        }
        let base = env.home.appendingPathComponent("Library/Developer/CoreSimulator/Devices")
        let items = devices.map { d in
            ScanItem(id: d.udid, title: d.name, subtitle: runtimeName(d.runtime),
                     url: base.appendingPathComponent(d.udid), token: d.udid)
        }
        return DiskScanner.measured(culprit, items: items, denied: false)
    }

    static func simulatorRuntimes(_ culprit: Culprit, env: ScanEnvironment) async -> DiskScanner.Resolved {
        guard let simctl = await DeveloperTools.simctlPath(runner: env.commandRunner) else {
            return .init(result: CulpritResult(culprit: culprit, status: .empty))
        }
        guard let out = try? await env.commandRunner.run(simctl, ["runtime", "list", "-j"]), out.succeeded else {
            return .init(result: CulpritResult(culprit: culprit, status: .unavailable("Xcode couldn't list simulator runtimes.")))
        }
        var usage: [String: Int] = [:]
        if let all = try? await env.commandRunner.run(simctl, ["list", "devices", "-j"]), all.succeeded,
           let devices = parseDevices(all.stdout) {
            for d in devices { usage[d.runtime, default: 0] += 1 }
        }
        let runtimes = parseRuntimes(out.stdout)
        let items = runtimes.map { r -> ScanItem in
            let used = usage[r.runtimeIdentifier] ?? 0
            let usedText = used == 0 ? "No simulators use this" : "Used by \(used) simulator\(used == 1 ? "" : "s")"
            return ScanItem(id: r.identifier, title: r.displayName,
                            subtitle: [usedText, r.build.map { "build \($0)" }].compactMap { $0 }.joined(separator: " · "),
                            token: r.identifier, bytes: r.sizeBytes, modified: r.lastUsed, isSuggested: used == 0)
        }
        if items.isEmpty { return .init(result: CulpritResult(culprit: culprit, status: .empty)) }
        return .init(result: CulpritResult(culprit: culprit, status: .found, items: items))
    }

    struct Device: Sendable { var udid: String; var name: String; var runtime: String }

    static func parseDevices(_ json: String) -> [Device]? {
        guard let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let byRuntime = root["devices"] as? [String: Any] else { return nil }
        var out: [Device] = []
        for (runtime, list) in byRuntime {
            for case let d as [String: Any] in (list as? [Any]) ?? [] {
                guard let udid = d["udid"] as? String, isUUID(udid) else { continue }
                out.append(Device(udid: udid, name: d["name"] as? String ?? "Simulator", runtime: runtime))
            }
        }
        return out.sorted { $0.name < $1.name }
    }

    struct Runtime: Sendable {
        var identifier: String
        var runtimeIdentifier: String
        var displayName: String
        var build: String?
        var sizeBytes: Int64
        var lastUsed: Date?
    }

    static func parseRuntimes(_ json: String) -> [Runtime] {
        guard let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let iso = ISO8601DateFormatter()
        var out: [Runtime] = []
        for case let r as [String: Any] in root.values {
            guard let id = r["identifier"] as? String, isUUID(id) else { continue }
            if let deletable = r["deletable"] as? Bool, !deletable { continue }
            let runtimeID = r["runtimeIdentifier"] as? String ?? ""
            let version = r["version"] as? String
            let name = runtimeName(runtimeID, fallbackVersion: version)
            let size = (r["sizeBytes"] as? NSNumber)?.int64Value ?? 0
            let lastUsed = (r["lastUsedAt"] as? String).flatMap { iso.date(from: $0) }
            out.append(Runtime(identifier: id, runtimeIdentifier: runtimeID, displayName: name,
                               build: r["build"] as? String, sizeBytes: size, lastUsed: lastUsed))
        }
        return out.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// "com.apple.CoreSimulator.SimRuntime.iOS-17-2" → "iOS 17.2"
    static func runtimeName(_ id: String, fallbackVersion: String? = nil) -> String {
        guard let last = id.split(separator: ".").last else { return fallbackVersion ?? id }
        let parts = last.split(separator: "-")
        guard let platform = parts.first else { return id }
        let version = parts.dropFirst().joined(separator: ".")
        let name = platform == "xrOS" ? "visionOS" : String(platform)
        return version.isEmpty ? "\(name) \(fallbackVersion ?? "")".trimmingCharacters(in: .whitespaces) : "\(name) \(version)"
    }

    static func isUUID(_ s: String) -> Bool { UUID(uuidString: s) != nil }

    // MARK: Time Machine

    static func snapshots(_ culprit: Culprit, env: ScanEnvironment) async -> DiskScanner.Resolved {
        guard let out = try? await env.commandRunner.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"]), out.succeeded else {
            return .init(result: CulpritResult(culprit: culprit, status: .empty))
        }
        let dates = parseSnapshotDates(out.stdout)
        // Time Machine compares the disk with the newest one at the next backup; without it that backup can be much
        // bigger. So the newest is the user's own choice (the dates sort as text).
        let newest = dates.max()
        let items = dates.map { date in
            ScanItem(id: date, title: snapshotTitle(date), subtitle: date == newest ? "The newest. Your next backup builds on it." : nil,
                     token: date, isSuggested: date != newest)
        }
        if items.isEmpty { return .init(result: CulpritResult(culprit: culprit, status: .empty)) }
        return .init(result: CulpritResult(
            culprit: culprit, status: .found, items: items,
            note: "macOS doesn't say how much space these use."
        ))
    }

    /// Snapshot dates like "2024-05-01-101010" from `tmutil listlocalsnapshots /` output.
    static func parseSnapshotDates(_ output: String) -> [String] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            guard line.contains("com.apple.TimeMachine.") else { return nil }
            guard let range = line.range(of: #"\d{4}-\d{2}-\d{2}-\d{6}"#, options: .regularExpression) else { return nil }
            return String(line[range])
        }
    }

    static func isValidSnapshotDate(_ s: String) -> Bool {
        s.range(of: #"^\d{4}-\d{2}-\d{2}-\d{6}$"#, options: .regularExpression) != nil
    }

    static func snapshotTitle(_ token: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        guard let date = f.date(from: token) else { return "Snapshot \(token)" }
        return "Snapshot from \(date.formatted(date: .abbreviated, time: .shortened))"
    }
}
