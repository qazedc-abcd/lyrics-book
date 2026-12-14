// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

package com.zccc.lyricsbook

import android.app.Activity
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.print.PrintAttributes
import android.print.SilentPdfPrinter
import android.view.View
import android.view.ViewGroup
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import org.json.JSONObject
import org.json.JSONTokener

/**
 * 阶段一（HTML → 逻辑矢量 PDF）的 Android 实现。
 *
 * Dart 侧通过 LocalBookServer 托管离线 HTML（含字体与 assets/js），本类用不可见的
 * WebView 加载该 127.0.0.1 地址，轮询 data-paged-done / data-paged-error 等待
 * Paged.js 渲染完成，再用 [SilentPdfPrinter] 把 WebView 的打印适配器直接写成矢量 PDF。
 */
class HtmlToPdfBridge(private val activity: Activity) {
    private val handler = Handler(Looper.getMainLooper())
    private var webView: WebView? = null
    private var timeoutRunnable: Runnable? = null
    private var callback: ((ByteArray?, String?) -> Unit)? = null
    private var finished = true
    private var pageWidthMm = 148.0
    private var pageHeightMm = 210.0

    fun render(
        url: String,
        widthMm: Double,
        heightMm: Double,
        timeoutMs: Int,
        onResult: (ByteArray?, String?) -> Unit,
    ) {
        if (!finished) {
            onResult(null, "已有导出任务正在进行")
            return
        }
        finished = false
        callback = onResult
        pageWidthMm = widthMm
        pageHeightMm = heightMm

        val density = activity.resources.displayMetrics.density
        val widthPx = ((widthMm / 25.4) * 96 * density).toInt().coerceAtLeast(1)
        val heightPx = ((heightMm / 25.4) * 96 * density).toInt().coerceAtLeast(1)

        val web = WebView(activity)
        webView = web
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.allowFileAccess = false
        web.settings.allowContentAccess = false
        web.setBackgroundColor(Color.TRANSPARENT)
        web.layoutParams = ViewGroup.LayoutParams(widthPx, heightPx)
        // 离屏布局：让 Paged.js 有与纸张一致的 viewport 尺寸
        web.measure(
            View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(heightPx, View.MeasureSpec.EXACTLY),
        )
        web.layout(0, 0, widthPx, heightPx)

        web.webViewClient = object : WebViewClient() {
            override fun onPageFinished(view: WebView?, pageUrl: String?) {
                if (view != null) poll(view)
            }

            override fun onReceivedError(
                view: WebView?,
                request: WebResourceRequest?,
                error: WebResourceError?,
            ) {
                if (request?.isForMainFrame == true) {
                    finish(null, "加载本地页面失败: ${error?.description}")
                }
            }
        }
        web.loadUrl(url)

        val timeout = Runnable { finish(null, "渲染超时（${timeoutMs}ms）") }
        timeoutRunnable = timeout
        handler.postDelayed(timeout, timeoutMs.toLong().coerceAtLeast(1000L))
    }

    private fun poll(web: WebView) {
        if (finished) return
        val script = "(function(){var d=document.documentElement;" +
            "return JSON.stringify({done:d.getAttribute('data-paged-done')," +
            "pages:d.getAttribute('data-paged-pages')," +
            "error:d.getAttribute('data-paged-error')});})()"
        web.evaluateJavascript(script) { raw ->
            if (finished) return@evaluateJavascript
            val state = parseState(raw)
            if (state == null) {
                schedulePoll(web)
                return@evaluateJavascript
            }
            val error = state.optString("error")
            when {
                error.isNotEmpty() -> finish(null, "页面渲染失败: $error")
                state.optString("done") == "1" -> printPage(web)
                else -> schedulePoll(web)
            }
        }
    }

    private fun schedulePoll(web: WebView) {
        if (finished) return
        handler.postDelayed({ poll(web) }, 150)
    }

    private fun parseState(raw: String?): JSONObject? {
        if (raw.isNullOrEmpty() || raw == "null") return null
        return try {
            // evaluateJavascript 返回的是“JSON 编码过的字符串”，需要再解一层
            val inner = JSONTokener(raw).nextValue()
            when (inner) {
                is String -> JSONObject(inner)
                is JSONObject -> inner
                else -> null
            }
        } catch (parseError: Exception) {
            null
        }
    }

    private fun printPage(web: WebView) {
        if (finished) return
        try {
            val adapter = web.createPrintDocumentAdapter("lyrics_book")
            val widthMils = (pageWidthMm * 1000.0 / 25.4).toInt()
            val heightMils = (pageHeightMm * 1000.0 / 25.4).toInt()
            val attributes = PrintAttributes.Builder()
                .setMediaSize(
                    PrintAttributes.MediaSize(
                        "lyrics_book",
                        "Lyrics Book",
                        widthMils,
                        heightMils,
                    ),
                )
                .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
                .setColorMode(PrintAttributes.COLOR_MODE_COLOR)
                .setResolution(PrintAttributes.Resolution("lyrics_book", "Lyrics Book", 300, 300))
                .build()
            SilentPdfPrinter.print(
                activity,
                adapter,
                attributes,
                object : SilentPdfPrinter.Callback {
                    override fun onSuccess(pdf: ByteArray) {
                        handler.post { finish(pdf, null) }
                    }

                    override fun onError(message: String) {
                        handler.post { finish(null, message) }
                    }
                },
            )
        } catch (error: Throwable) {
            finish(null, "打印 WebView 失败: ${error.message}")
        }
    }

    private fun finish(pdf: ByteArray?, error: String?) {
        if (finished) return
        finished = true
        timeoutRunnable?.let { handler.removeCallbacks(it) }
        timeoutRunnable = null
        webView?.let { web ->
            web.stopLoading()
            web.loadUrl("about:blank")
            web.destroy()
        }
        webView = null
        val cb = callback
        callback = null
        cb?.invoke(pdf, error)
    }
}
