import Cocoa
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate {
  var window: NSWindow!
  var webView: WKWebView!

  func applicationDidFinishLaunching(_ notification: Notification) {
    startOpenCodeIfNeeded()

    let rect = NSRect(x: 0, y: 0, width: 1280, height: 840)
    window = NSWindow(
      contentRect: rect,
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.title = "HEX"
    window.backgroundColor = NSColor(red: 0.09, green: 0.09, blue: 0.09, alpha: 1)
    window.center()
    window.setFrameAutosaveName("HEX.main")
    window.minSize = NSSize(width: 800, height: 520)

    let config = WKWebViewConfiguration()
    config.preferences.setValue(true, forKey: "developerExtrasEnabled")
    webView = WKWebView(frame: window.contentView?.bounds ?? rect, configuration: config)
    webView.autoresizingMask = [.width, .height]
    webView.navigationDelegate = self
    webView.allowsBackForwardNavigationGestures = false
    webView.setValue(false, forKey: "drawsBackground")
    if #available(macOS 13.3, *) {
      webView.isInspectable = true
    }
    window.contentView = webView

    let page = Bundle.main.object(forInfoDictionaryKey: "HEXURL") as? String
      ?? "https://hex-mind.github.io/"
    if let url = URL(string: page) {
      webView.load(URLRequest(url: url))
    }

    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    true
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
      webView.load(URLRequest(url: url))
      decisionHandler(.cancel)
      return
    }
    decisionHandler(.allow)
  }

  private func startOpenCodeIfNeeded() {
    if portOpen(4096) { return }
    guard let binary = findOpenCode() else { return }
    let cors = Bundle.main.object(forInfoDictionaryKey: "HEXCORS") as? String
      ?? "https://hex-mind.github.io"
    let process = Process()
    process.executableURL = URL(fileURLWithPath: binary)
    process.arguments = [
      "serve", "--hostname", "127.0.0.1", "--port", "4096", "--cors", cors,
    ]
    let log = "/tmp/hex-opencode.log"
    FileManager.default.createFile(atPath: log, contents: nil)
    let logHandle = FileHandle(forWritingAtPath: log)
    process.standardOutput = logHandle
    process.standardError = logHandle
    try? process.run()
  }

  private func findOpenCode() -> String? {
    var search = [
      NSHomeDirectory() + "/.opencode/bin/opencode",
      NSHomeDirectory() + "/.local/share/opencode/bin/opencode",
      "/opt/homebrew/bin/opencode",
      "/usr/local/bin/opencode",
    ]
    let path = ProcessInfo.processInfo.environment["PATH"] ?? ""
    for dir in path.split(separator: ":") {
      search.append("\(dir)/opencode")
    }
    return search.first { FileManager.default.isExecutableFile(atPath: $0) }
  }

  private func portOpen(_ port: in_port_t) -> Bool {
    let sock = socket(AF_INET, SOCK_STREAM, 0)
    if sock < 0 { return false }
    defer { close(sock) }
    var addr = sockaddr_in()
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = port.bigEndian
    addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
    let ok = withUnsafePointer(to: &addr) { ptr in
      ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
        Darwin.connect(sock, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    return ok == 0
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
