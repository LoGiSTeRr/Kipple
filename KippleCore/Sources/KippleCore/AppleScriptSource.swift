import Foundation

/// Builds the AppleScript the app runs for Finder and administrator actions.
/// Kept here (not in the app) so the escaping can be unit-tested: these scripts can run as root.
public enum AppleScriptSource {
    /// An AppleScript string literal. Backslashes and quotes are escaped, so text can never end the string.
    public static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// Ask Finder to move items to the Trash (Finder asks for a password if they belong to the system).
    public static func trashWithFinder(_ paths: [String]) -> String {
        var lines = ["set itemsToTrash to {}"]
        for path in paths {
            lines.append("set end of itemsToTrash to (POSIX file \(quote(path)) as alias)")
        }
        // A big Trash or a password prompt can take longer than AppleScript's default two minutes: without a
        // longer timeout Kipple would report "nothing was removed" while Finder is still working.
        lines.append("with timeout of 3600 seconds")
        lines.append("tell application \"Finder\" to delete itemsToTrash")
        lines.append("end timeout")
        return lines.joined(separator: "\n")
    }

    public static let emptyTrash = "with timeout of 3600 seconds\ntell application \"Finder\" to empty trash\nend timeout"

    /// `do shell script … with administrator privileges`. Every argument is passed through
    /// AppleScript's own `quoted form of`, so no argument can inject shell syntax.
    public static func administratorShell(_ commands: [[String]], prompt: String) -> String {
        let shell = commands.map { command in
            command.map { "quoted form of \(quote($0))" }.joined(separator: " & \" \" & ")
        }.joined(separator: " & \" ; \" & ")
        return "do shell script (\(shell)) with prompt \(quote(prompt)) with administrator privileges"
    }
}
