import Foundation
import HarborCore

/// What the pane beside a session shows: a file, a web page, or a phone's screen.
/// A simulator travels as a harbor-device URL, so the pane keeps one kind of value.
enum PreviewItem: Equatable {
    case file(URL), web(URL), iOSSimulator(udid: String), android(avd: String)

    private static let deviceScheme = "harbor-device"

    init(_ url: URL) {
        switch url.scheme {
        case "http", "https": self = .web(url)
        case Self.deviceScheme where url.host == "ios": self = .iOSSimulator(udid: url.lastPathComponent)
        case Self.deviceScheme where url.host == "android": self = .android(avd: url.lastPathComponent)
        default: self = .file(url)
        }
    }

    static func iOSSimulatorURL(_ udid: String) -> URL { URL(string: "\(deviceScheme)://ios/\(udid)")! }
    static func androidURL(_ avd: String) -> URL { URL(string: "\(deviceScheme)://android/\(avd)")! }
    var isDevice: Bool { switch self { case .iOSSimulator, .android: true; default: false } }
}
