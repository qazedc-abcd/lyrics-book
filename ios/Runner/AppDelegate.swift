// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var htmlToPdfChannel: FlutterMethodChannel?
  private var htmlToPdfBridge: HtmlToPdfBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let bridge = HtmlToPdfBridge()
    let channel = FlutterMethodChannel(
      name: "lyrics_book/html_to_pdf",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak bridge] call, result in
      bridge?.handle(call: call, result: result)
    }
    htmlToPdfBridge = bridge
    htmlToPdfChannel = channel
  }
}

/// 阶段一（HTML → 逻辑矢量 PDF）的 iOS 实现：
/// 用挂在 keyWindow 上的透明 WKWebView 加载 Dart 侧 LocalBookServer 页面，
/// 轮询 data-paged-done / data-paged-error 等待 Paged.js 完成后，
/// 经零边距 UIPrintPageRenderer + UIGraphicsPDFRenderer 输出矢量 PDF 并立即移除视图。
private final class HtmlToPdfBridge: NSObject, WKNavigationDelegate {
  private var webView: WKWebView?
  private var pollTimer: Timer?
  private var timeoutWorkItem: DispatchWorkItem?
  private var pendingResult: FlutterResult?
  private var pageWidthPoints: CGFloat = 148.0 / 25.4 * 72.0
  private var pageHeightPoints: CGFloat = 210.0 / 25.4 * 72.0
  private var finished = true

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "renderHtmlToPdf" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
      let urlString = args["url"] as? String,
      let url = URL(string: urlString)
    else {
      result(FlutterError(code: "INVALID_ARGS", message: "缺少 url 参数", details: nil))
      return
    }
    guard finished else {
      result(FlutterError(code: "BUSY", message: "已有导出任务正在进行", details: nil))
      return
    }
    let widthMm = (args["pageWidthMm"] as? NSNumber)?.doubleValue ?? 148.0
    let heightMm = (args["pageHeightMm"] as? NSNumber)?.doubleValue ?? 210.0
    let timeoutMs = (args["timeoutMs"] as? NSNumber)?.intValue ?? 120000

    guard let window = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .flatMap({ $0.windows })
      .first(where: { $0.isKeyWindow })
    else {
      result(FlutterError(code: "NO_WINDOW", message: "找不到应用窗口", details: nil))
      return
    }

    finished = false
    pendingResult = result
    pageWidthPoints = CGFloat(widthMm) / 25.4 * 72.0
    pageHeightPoints = CGFloat(heightMm) / 25.4 * 72.0

    let frame = CGRect(x: 0, y: 0, width: pageWidthPoints, height: pageHeightPoints)
    let configuration = WKWebViewConfiguration()
    let web = WKWebView(frame: frame, configuration: configuration)
    web.isOpaque = false
    web.backgroundColor = .clear
    web.isUserInteractionEnabled = false
    web.alpha = 0.01
    web.navigationDelegate = self
    window.addSubview(web)
    webView = web
    web.load(URLRequest(url: url))

    pollTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
      self?.poll()
    }

    let timeout = DispatchWorkItem { [weak self] in
      self?.finish(error: "渲染超时（\(timeoutMs)ms）")
    }
    timeoutWorkItem = timeout
    DispatchQueue.main.asyncAfter(
      deadline: .now() + .milliseconds(max(timeoutMs, 1000)),
      execute: timeout
    )
  }

  private func poll() {
    guard !finished, let web = webView else { return }
    let script =
      "(function(){var d=document.documentElement;"
      + "return JSON.stringify({done:d.getAttribute('data-paged-done'),"
      + "pages:d.getAttribute('data-paged-pages'),"
      + "error:d.getAttribute('data-paged-error')});})()"
    web.evaluateJavaScript(script) { [weak self] value, _ in
      guard let self = self, !self.finished,
        let raw = value as? String,
        let data = raw.data(using: .utf8),
        let state = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
      else {
        return
      }
      if let error = state["error"] as? String, !error.isEmpty {
        self.finish(error: "页面渲染失败: \(error)")
        return
      }
      if (state["done"] as? String) == "1" {
        self.renderPdf()
      }
    }
  }

  private func renderPdf() {
    guard !finished, let web = webView else { return }
    let pageRect = CGRect(x: 0, y: 0, width: pageWidthPoints, height: pageHeightPoints)
    let printRenderer = ZeroMarginPrintPageRenderer(
      pageWidth: pageWidthPoints,
      pageHeight: pageHeightPoints
    )
    printRenderer.addPrintFormatter(web.viewPrintFormatter(), startingAtPageAt: 0)

    let pdfRenderer = UIGraphicsPDFRenderer(bounds: pageRect)
    let data = pdfRenderer.pdfData { context in
      printRenderer.prepare(forLiveRendering: false, in: context)
      let pageCount = max(printRenderer.numberOfPages, 1)
      for index in 0..<pageCount {
        context.beginPage()
        printRenderer.drawPage(at: index, in: context.cgContext)
      }
    }
    finish(data: data)
  }

  func webView(
    _ webView: WKWebView,
    didFail navigation: WKNavigation!,
    withError error: Error
  ) {
    finish(error: "加载本地页面失败: \(error.localizedDescription)")
  }

  func webView(
    _ webView: WKWebView,
    didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    finish(error: "加载本地页面失败: \(error.localizedDescription)")
  }

  private func finish(data: Data? = nil, error: String? = nil) {
    if finished { return }
    finished = true
    pollTimer?.invalidate()
    pollTimer = nil
    timeoutWorkItem?.cancel()
    timeoutWorkItem = nil
    webView?.stopLoading()
    webView?.removeFromSuperview()
    webView = nil
    let callback = pendingResult
    pendingResult = nil
    DispatchQueue.main.async {
      if let error = error {
        callback?(FlutterError(code: "PDF_RENDER_FAILED", message: error, details: nil))
      } else if let data = data {
        callback?(FlutterStandardTypedData(bytes: data))
      } else {
        callback?(FlutterError(code: "PDF_RENDER_FAILED", message: "未生成 PDF 数据", details: nil))
      }
    }
  }
}

/// 零边距打印渲染器：paperRect 与 printableRect 都等于纸张尺寸（页边距由 Paged.js 页面盒负责）。
private final class ZeroMarginPrintPageRenderer: UIPrintPageRenderer {
  private let pageWidth: CGFloat
  private let pageHeight: CGFloat

  init(pageWidth: CGFloat, pageHeight: CGFloat) {
    self.pageWidth = pageWidth
    self.pageHeight = pageHeight
    super.init()
  }

  override var paperRect: CGRect {
    return CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
  }

  override var printableRect: CGRect {
    return paperRect
  }
}
