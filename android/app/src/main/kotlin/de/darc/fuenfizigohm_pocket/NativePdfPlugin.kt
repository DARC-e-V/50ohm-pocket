// Native PDF accessibility integration adapted from the DARC app.
package de.darc.fuenfizigohm

import android.content.Context
import android.content.Intent
import android.content.ClipData
import android.content.ActivityNotFoundException
import androidx.core.content.FileProvider
import kotlinx.coroutines.withContext
import android.content.res.Configuration
import android.graphics.RectF
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ext.SdkExtensions
import android.util.SparseArray
import android.view.View
import android.widget.FrameLayout
import androidx.core.view.doOnAttach
import androidx.core.view.doOnLayout
import androidx.pdf.PdfDocument
import androidx.pdf.SandboxedPdfLoader
import androidx.pdf.view.PdfView
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/** Use Android's PDF text accessibility support only where the framework has it. */
internal fun supportsTalkBackPdf(): Boolean =
    Build.VERSION.SDK_INT >= 35 ||
        (Build.VERSION.SDK_INT >= 31 && SdkExtensions.getExtensionVersion(31) >= 13)

class NativePdfPlugin : FlutterPlugin {
    private var supportChannel: MethodChannel? = null
    private var supportScope: CoroutineScope? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        supportScope = scope
        supportChannel = MethodChannel(binding.binaryMessenger, "de.darc.50ohm/pdf-support").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(supportsTalkBackPdf())
                    "prepareAsset" -> {
                        val asset = call.arguments as? String
                        if (asset == null || !asset.startsWith("assets/pdf/") ||
                            asset.contains("..") || !asset.endsWith(".pdf")) {
                            result.error("invalid_asset", "Invalid PDF asset", null)
                        } else scope.launch {
                            try {
                                val file = withContext(Dispatchers.IO) {
                                    val directory = File(binding.applicationContext.cacheDir, "native-pdf")
                                    check(directory.exists() || directory.mkdirs())
                                    val target = File(directory, File(asset).name)
                                    val temporary = File.createTempFile("pdf-", ".tmp", directory)
                                    try {
                                        val key = binding.flutterAssets.getAssetFilePathByName(asset)
                                        binding.applicationContext.assets.open(key).use { input ->
                                            temporary.outputStream().use { output -> input.copyTo(output) }
                                        }
                                        check(temporary.renameTo(target))
                                    } finally { temporary.delete() }
                                    target.absolutePath
                                }
                                result.success(file)
                            } catch (error: Exception) {
                                if (error is CancellationException) throw error
                                result.error("asset_failed", "PDF asset could not be read", null)
                            }
                        }
                    }
                    "openExternally" -> {
                        val path = call.arguments as? String
                        try {
                            require(path != null)
                            val context = binding.applicationContext
                            val directory = File(context.cacheDir, "native-pdf").canonicalFile
                            val file = File(path).canonicalFile
                            require(file.parentFile == directory && file.isFile && file.extension == "pdf")
                            val uri = FileProvider.getUriForFile(context, "${context.packageName}.pdf-files", file)
                            context.startActivity(Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/pdf")
                                clipData = ClipData.newRawUri("PDF", uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            })
                            result.success(null)
                        } catch (_: ActivityNotFoundException) {
                            result.error("no_pdf_app", "No PDF app is installed", null)
                        } catch (_: Exception) {
                            result.error("open_failed", "PDF could not be opened", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        binding.platformViewRegistry.registerViewFactory(
            "de.darc.50ohm/android-pdf", TalkBackPdfFactory(binding.binaryMessenger)
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        supportChannel?.setMethodCallHandler(null)
        supportChannel = null
        supportScope?.cancel()
        supportScope = null
    }
}

private class TalkBackPdfFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        TalkBackPdfView(context, viewId, messenger)
}

private class TalkBackPdfView(context: Context, viewId: Int, messenger: BinaryMessenger) :
    PlatformView, MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "de.darc.50ohm/android-pdf/$viewId")
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val handler = Handler(Looper.getMainLooper())
    private val container = FrameLayout(context)
    private var pdfView: PdfView? = null
    private var document: PdfDocument? = null
    private var opening: MethodChannel.Result? = null
    private var jumping: MethodChannel.Result? = null
    private var targetPage = 1
    private var disposed = false
    private var ready = false
    private var lastReportedPage: Int? = null
    private val timeout = Runnable {
        opening?.error("open_failed", "PDF content could not be loaded", null)
        opening = null
        jumping?.error("page_failed", "PDF page could not be displayed", null)
        jumping = null
    }
    private val viewportListener = object : PdfView.OnViewportChangedListener {
        override fun onViewportChanged(
            firstVisiblePage: Int,
            visiblePagesCount: Int,
            pageLocations: SparseArray<RectF>,
            zoomLevel: Float,
        ) {
            reportPage()
        }
    }
    private val contentListener = PdfView.OnFirstContentLoadListener {
        if (!disposed) {
            ready = true
            pdfView?.scrollToPage(targetPage - 1)
            reportPage()
        }
    }

    init {
        channel.setMethodCallHandler(this)
        if (supportsTalkBackPdf()) {
            val configuration = Configuration(context.resources.configuration).apply {
                setLocale(Locale.GERMANY)
            }
            // German labels for native PDF controls; PDF text nodes stay intact.
            pdfView = PdfView(context.createConfigurationContext(configuration)).also {
                it.addOnViewportChangedListener(viewportListener)
                it.addOnFirstContentLoadListener(contentListener)
                container.addView(it, FrameLayout.LayoutParams(-1, -1))
            }
        }
    }

    override fun getView(): View = container

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "dispose") {
            dispose()
            result.success(null)
            return
        }
        if (disposed || pdfView == null) {
            result.error("unsupported", "Native PDF accessibility is unavailable", null)
            return
        }
        when (call.method) {
            "open" -> open(call, result)
            "setAppearance" -> {
                applyAppearance(call.arguments as? Boolean ?: false)
                result.success(null)
            }
            "goToPage" -> {
                val page = call.arguments as? Int
                val count = document?.pageCount ?: 0
                if (!ready || opening != null || page == null || page !in 1..count) {
                    result.error("invalid_page", "Invalid PDF page", null)
                    return
                }
                jumping?.error("superseded", "Another page was requested", null)
                jumping = result
                targetPage = page
                startTimeout()
                pdfView?.scrollToPage(page - 1)
                reportPage()
            }
            else -> result.notImplemented()
        }
    }

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        applyAppearance(call.argument<Boolean>("darkMode") ?: false)
        val path = call.argument<String>("path")
        if (path == null || document != null || opening != null) {
            result.error("open_failed", "PDF could not be opened", null)
            return
        }
        opening = result
        startTimeout()
        scope.launch {
            var loaded: PdfDocument? = null
            try {
                loaded = SandboxedPdfLoader(container.context).openDocument(Uri.fromFile(File(path)))
                if (disposed || opening == null) {
                    loaded.close()
                    return@launch
                }
                require(loaded.pageCount > 0) { "Empty PDF" }
                targetPage = (call.argument<Int>("initialPage") ?: 1).coerceIn(1, loaded.pageCount)
                document = loaded
                // A cached document can load before Flutter has attached and
                // sized the hybrid platform view. PdfView needs both before
                // it can start collecting and rendering document content.
                pdfView?.doOnAttach { attached ->
                    attached.doOnLayout {
                        if (!disposed && document === loaded) {
                            pdfView?.pdfDocument = loaded
                        }
                    }
                }
            } catch (error: Exception) {
                if (document !== loaded) loaded?.close()
                if (error is CancellationException) throw error
                handler.removeCallbacks(timeout)
                opening?.error("open_failed", "PDF could not be opened", null)
                opening = null
            }
        }
    }

    private fun applyAppearance(dark: Boolean) {
        val background = if (dark) Color.rgb(18, 18, 18) else Color.rgb(238, 238, 238)
        container.setBackgroundColor(background)
        pdfView?.setBackgroundColor(background)
    }

    private fun reportPage() {
        val view = pdfView ?: return
        val doc = document ?: return
        if (!ready || disposed || view.width == 0 || view.height == 0) return
        // scrollToPage centers the requested page. The first visible page may
        // still be its neighbour, so use the page at the viewport's centre.
        val page = (view.viewToPdfPoint(view.width / 2f, view.height / 2f)?.pageNum
            ?: view.firstVisiblePage) + 1
        if (page !in 1..doc.pageCount) return
        if ((opening != null || jumping != null) && page != targetPage) return
        handler.removeCallbacks(timeout)
        val opened = opening
        opening = null
        opened?.success(mapOf("pagesCount" to doc.pageCount, "page" to page))
        val jumped = jumping
        jumping = null
        jumped?.success(page)
        if (lastReportedPage != page) {
            lastReportedPage = page
            channel.invokeMethod("pageChanged", page)
        }
    }

    private fun startTimeout() {
        handler.removeCallbacks(timeout)
        handler.postDelayed(timeout, 30_000)
    }

    override fun dispose() {
        if (disposed) return
        disposed = true
        handler.removeCallbacks(timeout)
        opening?.error("disposed", "PDF reader was closed", null)
        jumping?.error("disposed", "PDF reader was closed", null)
        opening = null
        jumping = null
        scope.cancel()
        pdfView?.removeOnViewportChangedListener(viewportListener)
        pdfView?.removeOnFirstContentLoadListener(contentListener)
        container.removeAllViews()
        pdfView = null
        document?.close()
        document = null
        channel.setMethodCallHandler(null)
    }
}
