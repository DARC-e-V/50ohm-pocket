// Native PDFKit integration adapted from the DARC app.
import Flutter
import PDFKit
import UIKit

final class NativePdfViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    NativePdfView(frame: frame, viewId: viewId, messenger: messenger)
  }
}

private final class LaidOutPdfView: PDFView {
  var onLayout: (() -> Void)?

  override func layoutSubviews() {
    super.layoutSubviews()
    guard window != nil, bounds.width > 0, bounds.height > 0, let callback = onLayout else { return }
    onLayout = nil
    callback()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil { setNeedsLayout() }
  }
}

/// Keep PDFKit's own text and accessibility hierarchy, without flattening it
/// into a single label or a rendered image.
private final class NativePdfView: NSObject, FlutterPlatformView {
  private let pdfView: LaidOutPdfView
  private let channel: FlutterMethodChannel
  private var pageObserver: NSObjectProtocol?
  private var opening: FlutterResult?

  init(frame: CGRect, viewId: Int64, messenger: FlutterBinaryMessenger) {
    pdfView = LaidOutPdfView(frame: frame)
    channel = FlutterMethodChannel(name: "de.darc.50ohm/ios-pdf/\(viewId)", binaryMessenger: messenger)
    super.init()
    pdfView.autoScales = true
    pdfView.displayMode = .singlePage
    pdfView.displayDirection = .vertical
    pdfView.backgroundColor = .systemBackground
    pdfView.accessibilityLanguage = "de-DE"
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "disposed", message: "PDF reader was closed", details: nil))
        return
      }
      switch call.method {
      case "open":
        self.open(call.arguments, result: result)
      case "goToPage":
        guard let number = call.arguments as? Int,
              let document = self.pdfView.document,
              number >= 1, number <= document.pageCount,
              let page = document.page(at: number - 1) else {
          result(FlutterError(code: "invalid_page", message: "Invalid PDF page", details: nil))
          return
        }
        self.pdfView.go(to: page)
        result(self.currentPageNumber())
      case "setAppearance":
        self.pdfView.overrideUserInterfaceStyle = (call.arguments as? Bool ?? false) ? .dark : .light
        result(nil)
      case "dispose":
        self.close()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { pdfView }

  private func open(_ arguments: Any?, result: @escaping FlutterResult) {
    close()
    guard let arguments = arguments as? [String: Any],
          let path = arguments["path"] as? String,
          let document = PDFDocument(url: URL(fileURLWithPath: path)),
          !document.isLocked, document.pageCount > 0 else {
      result(FlutterError(code: "open_failed", message: "PDF could not be opened", details: nil))
      return
    }
    let requested = arguments["initialPage"] as? Int ?? 1
    let initialPage = min(max(requested, 1), document.pageCount)
    pdfView.overrideUserInterfaceStyle = (arguments["darkMode"] as? Bool ?? false) ? .dark : .light
    opening = result
    pdfView.document = document
    // Flutter initially gives platform views a zero-sized frame. Position the
    // requested page after PDFKit has finished its first usable layout.
    pdfView.onLayout = { [weak self] in
      DispatchQueue.main.async { [weak self] in
        guard let self = self, let result = self.opening else { return }
        self.opening = nil
        guard let page = document.page(at: initialPage - 1) else {
          result(FlutterError(code: "open_failed", message: "PDF page is unavailable", details: nil))
          return
        }
        self.pdfView.layoutDocumentView()
        self.pdfView.go(to: page)
        self.pageObserver = NotificationCenter.default.addObserver(
          forName: .PDFViewPageChanged, object: self.pdfView, queue: .main
        ) { [weak self] _ in
          guard let self = self, let page = self.currentPageNumber() else { return }
          self.channel.invokeMethod("pageChanged", arguments: page)
        }
        result(["pagesCount": document.pageCount, "page": self.currentPageNumber() ?? initialPage])
      }
    }
    pdfView.setNeedsLayout()
    pdfView.layoutIfNeeded()
  }

  private func currentPageNumber() -> Int? {
    guard let document = pdfView.document, let page = pdfView.currentPage else { return nil }
    let index = document.index(for: page)
    return index == NSNotFound ? nil : index + 1
  }

  private func close() {
    if let observer = pageObserver {
      NotificationCenter.default.removeObserver(observer)
      pageObserver = nil
    }
    pdfView.onLayout = nil
    let pending = opening
    opening = nil
    pending?(FlutterError(code: "disposed", message: "PDF reader was closed", details: nil))
    pdfView.document = nil
  }

  deinit {
    if let observer = pageObserver { NotificationCenter.default.removeObserver(observer) }
    channel.setMethodCallHandler(nil)
  }
}
