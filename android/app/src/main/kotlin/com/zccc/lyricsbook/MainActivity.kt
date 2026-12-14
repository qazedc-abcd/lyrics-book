// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only
package com.zccc.lyricsbook

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var bridge: HtmlToPdfBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val renderer = HtmlToPdfBridge(this)
        bridge = renderer
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            if (call.method != METHOD_RENDER) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val url = call.argument<String>("url")
            if (url.isNullOrEmpty()) {
                result.error("INVALID_ARGS", "缺少 url 参数", null)
                return@setMethodCallHandler
            }
            val widthMm = call.argument<Double>("pageWidthMm") ?: 148.0
            val heightMm = call.argument<Double>("pageHeightMm") ?: 210.0
            val timeoutMs = call.argument<Int>("timeoutMs") ?: 120000
            renderer.render(url, widthMm, heightMm, timeoutMs) { bytes, error ->
                when {
                    error != null -> result.error("PDF_RENDER_FAILED", error, null)
                    bytes == null -> result.error("PDF_RENDER_FAILED", "未生成 PDF 数据", null)
                    else -> result.success(bytes)
                }
            }
        }
    }

    companion object {
        private const val CHANNEL_NAME = "lyrics_book/html_to_pdf"
        private const val METHOD_RENDER = "renderHtmlToPdf"
    }
}
