import Foundation

/// One tmux pane as reported by `list-panes`.
public struct PaneSnapshot: Equatable {
    public let session: String
    public let paneID: String
    public let isActive: Bool
    public let command: String
    public let path: String
    public let terminal: String
    public let title: String

    static let separator = "|~|"
    /// The title goes last because it is the only field that may contain the separator.
    public static let format = ["#{session_name}", "#{pane_id}", "#{pane_active}", "#{pane_current_command}",
                                "#{pane_current_path}", "#{pane_tty}", "#{pane_title}"].joined(separator: separator)

    public static func parse(_ output: String) -> [PaneSnapshot] {
        output.split(separator: "\n").compactMap { line in
            let parts = String(line).components(separatedBy: separator)
            guard parts.count >= 7 else { return nil }
            return PaneSnapshot(session: parts[0], paneID: parts[1], isActive: parts[2] == "1", command: parts[3],
                                path: parts[4], terminal: parts[5], title: parts[6...].joined(separator: separator))
        }
    }
}
