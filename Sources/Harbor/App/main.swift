import AppKit

if AutomationCommand.isAsked(CommandLine.arguments) { AutomationCommand.run(CommandLine.arguments) }

let application = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
