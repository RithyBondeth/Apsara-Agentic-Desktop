import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var dropChannel: FlutterMethodChannel?
  private var windowChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    if windowFrame.size.width < 1240 || windowFrame.size.height < 800 {
      windowFrame.size = NSSize(
        width: max(windowFrame.size.width, 1280),
        height: max(windowFrame.size.height, 820)
      )
    }
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 960, height: 640)

    // Seamless full-bleed macOS titlebar aligned with the custom 46px Flutter top bar.
    self.styleMask.insert(.fullSizeContentView)
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.isMovableByWindowBackground = false
    if #available(macOS 11.0, *) {
      self.toolbarStyle = .unified
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    dropChannel = FlutterMethodChannel(
      name: "dev.apsara/file_drop",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    registerForDraggedTypes([.fileURL])

    windowChannel = FlutterMethodChannel(
      name: "dev.apsara/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    windowChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "startDrag":
        if let event = NSApp.currentEvent {
          self.performDrag(with: event)
        }
        result(nil)
      case "toggleZoom":
        self.performZoom(nil)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}

extension MainFlutterWindow {
  @objc func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    if sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
      dropChannel?.invokeMethod("onDragHover", arguments: true)
      return .copy
    }
    return []
  }

  @objc func draggingExited(_ sender: NSDraggingInfo?) {
    dropChannel?.invokeMethod("onDragHover", arguments: false)
  }

  @objc func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    dropChannel?.invokeMethod("onDragHover", arguments: false)
    guard let urls = sender.draggingPasteboard.readObjects(
      forClasses: [NSURL.self],
      options: [.urlReadingFileURLsOnly: true]
    ) as? [URL], !urls.isEmpty else {
      return false
    }
    let paths = urls.map { $0.path }
    dropChannel?.invokeMethod("onFilesDropped", arguments: paths)
    return true
  }
}
