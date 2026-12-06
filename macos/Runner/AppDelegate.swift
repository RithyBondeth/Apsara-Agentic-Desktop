import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationDidFinishLaunching(_ notification: Notification) {
    // Load the bundled AppIcon directly from Assets.car / AppIcon.icns so the
    // macOS Dock immediately displays the Apsara icon even if iconservicesd cached an older one.
    if let icon = Bundle.main.image(forResource: NSImage.Name("AppIcon"))
      ?? Bundle.main.url(forResource: "AppIcon", withExtension: "icns").flatMap(NSImage.init(contentsOf:))
    {
      NSApp.applicationIconImage = icon
    }
    super.applicationDidFinishLaunching(notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
