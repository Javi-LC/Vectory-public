package dev.vectory.vectory

import android.content.ClipboardManager
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val imageReader = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vectory/image_clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method != "read") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val limit = call.arguments as? Int ?: 0
                if (limit !in 1..12582912) {
                    result.error("IMAGE_LIMIT", "Límite de imagen inválido.", null)
                    return@setMethodCallHandler
                }
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                val clip = clipboard.primaryClip
                val uri = if (clip != null && clip.itemCount > 0) clip.getItemAt(0).uri else null
                if (uri == null || uri.scheme != "content") {
                    result.success(null)
                    return@setMethodCallHandler
                }
                imageReader.execute {
                    try {
                        val bytes = contentResolver.openInputStream(uri)?.use { input ->
                            val output = ByteArrayOutputStream()
                            val buffer = ByteArray(65536)
                            while (true) {
                                val count = input.read(buffer)
                                if (count == -1) break
                                if (output.size() + count > limit) {
                                    throw IllegalArgumentException("La imagen supera el límite de 12 MB.")
                                }
                                output.write(buffer, 0, count)
                            }
                            output.toByteArray()
                        }
                        result.success(bytes)
                    } catch (exception: Exception) {
                        result.error("IMAGE_READ", exception.message, null)
                    }
                }
            }
    }

    override fun onDestroy() {
        imageReader.shutdown()
        super.onDestroy()
    }
}
