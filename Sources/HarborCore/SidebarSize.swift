import Foundation

/// The widths the sidebar can take.
public enum SidebarSize {
    public static let standard = 320.0
    public static let narrowest = 240.0
    public static let widest = 720.0
    /// One press of ⌘+ or ⌘−.
    public static let step = 40.0

    public static func clamp(_ width: Double) -> Double { min(max(width, narrowest), widest) }
}
