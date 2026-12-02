import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var dropChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    dropChannel = FlutterMethodChannel(
      name: "dev.apsara/file_drop",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    registerForDraggedTypes([.fileURL])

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
