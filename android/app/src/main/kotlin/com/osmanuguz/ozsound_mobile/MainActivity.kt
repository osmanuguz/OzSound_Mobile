package com.osmanuguz.ozsound_mobile

import android.content.Intent
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val channelName = "com.osmanuguz.ozsound/instagram"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "shareToInstagramStory") {
                    val imagePath = call.argument<String>("imagePath")
                    val contentUrl = call.argument<String>("contentUrl") ?: ""
                    val bgHex = call.argument<String>("bgColor") ?: "#0C0C0C"

                    if (imagePath.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }

                    try {
                        val file = File(imagePath)
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${applicationContext.packageName}.storyprovider",
                            file
                        )

                        val intent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                            setPackage("com.instagram.android")
                            setDataAndType(uri, "image/png")
                            putExtra("content_url", contentUrl)
                            putExtra("top_background_color", bgHex)
                            putExtra("bottom_background_color", bgHex)
                            putExtra("source_application", applicationContext.packageName)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }

                        grantUriPermission(
                            "com.instagram.android",
                            uri,
                            Intent.FLAG_GRANT_READ_URI_PERMISSION
                        )

                        if (intent.resolveActivity(packageManager) != null) {
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
