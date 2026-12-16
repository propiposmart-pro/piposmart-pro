package id.piposmart.pro.app

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.piposmart/file_provider"
        ).setMethodCallHandler { call, result ->
            if (call.method != "shareImageToWhatsApp") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val path = call.argument<String>("path")
            if (path == null) {
                result.error("invalid_path", "Receipt image is required.", null)
                return@setMethodCallHandler
            }

            try {
                val file = File(path).canonicalFile
                if (!file.isFile || !file.path.startsWith(cacheDir.canonicalPath + File.separator) ||
                    file.extension != "png"
                ) {
                    result.error("invalid_path", "Receipt image is outside the app cache.", null)
                    return@setMethodCallHandler
                }
                val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                val whatsappPackages = when (call.argument<Boolean>("isBusiness")) {
                    true -> listOf("com.whatsapp.w4b")
                    false -> listOf("com.whatsapp")
                    null -> listOf("com.whatsapp", "com.whatsapp.w4b")
                }
                val phone = call.argument<String>("phone")
                    ?.filter { it.isDigit() }
                    ?.takeIf { it.length >= 10 }

                for (whatsappPackage in whatsappPackages) {
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/png"
                        setPackage(whatsappPackage)
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra(Intent.EXTRA_TEXT, call.argument<String>("text").orEmpty())
                        // WhatsApp memakai JID ini untuk membuka chat langsung
                        // tanpa memaksa kasir mencari kontak secara manual.
                        if (phone != null) {
                            putExtra("jid", "$phone@s.whatsapp.net")
                            putExtra("com.whatsapp.intent.extra.jid", "$phone@s.whatsapp.net")
                        }
                        clipData = ClipData.newRawUri("Nota", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    try {
                        startActivity(intent)
                        result.success(null)
                        return@setMethodCallHandler
                    } catch (_: ActivityNotFoundException) {
                        // Try the next WhatsApp variant before falling back in Flutter.
                    }
                }
                result.error("whatsapp_unavailable", "WhatsApp is unavailable.", null)
            } catch (_: Exception) {
                result.error("receipt_share_failed", "Receipt could not be shared.", null)
            }
        }
    }
}
