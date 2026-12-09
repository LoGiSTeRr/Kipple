import Foundation
@testable import KippleCore

/// A throwaway folder that acts as a fake home directory.
final class TempHome {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("KippleTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    @discardableResult
    func makeDir(_ relative: String) throws -> URL {
        let dir = url.appendingPathComponent(relative, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @discardableResult
    func makeFile(_ relative: String, bytes: Int) throws -> URL {
        let file = url.appendingPathComponent(relative)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Random data so APFS can't compress or share it.
        var data = Data(count: bytes)
        data.withUnsafeMutableBytes { buffer in
            if let base = buffer.baseAddress { arc4random_buf(base, bytes) }
        }
        try data.write(to: file)
        return file
    }

    func path(_ relative: String) -> URL { url.appendingPathComponent(relative) }
}

/// Records trash calls instead of touching the real Trash.
final class FakeTrasher: Trashing, @unchecked Sendable {
    private let lock = NSLock()
    private var _trashed: [URL] = []
    var trashed: [URL] { lock.withLock { _trashed } }

    func trash(_ url: URL) throws -> URL? {
        lock.withLock { _trashed.append(url) }
        return URL(fileURLWithPath: "/tmp/fake-trash").appendingPathComponent(url.lastPathComponent)
    }
}

struct NoCommands: CommandRunning {
    func run(_ executable: String, _ arguments: [String]) async throws -> CommandResult {
        CommandResult(status: 1, stdout: "", stderr: "not in tests")
    }
}
