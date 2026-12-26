package com.mantheonum.mantheonum

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

  private const val CHANNEL = "mantheonum/capture"
  private lateinit var captureChannel: MethodChannel<Any?>

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    captureChannel = MethodChannel(flutterEngine.binaryMessenger, CHANNEL)
    handleIntent(intent)
  }

  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    handleIntent(intent)
  }

  /** Forwards Android share-sheet (ACTION_SEND) payloads to Flutter over `mantheonum/capture`. */
  private fun handleIntent(intent: Intent?) {
    val action = intent?.action ?: return
    if (action != Intent.ACTION_SEND) return
    val text: String? = intent.getStringExtra(Intent.EXTRA_TEXT)
    val url: String? = intent.getStringExtra(Intent.EXTRA_TEXT)?.takeIf { it.startsWith("http://") || it.startsWith("https://") }
    val stream: Uri? = intent.getParcelableExtra(Intent.EXTRA_STREAM) as Uri?
    val path: String? = stream?.toString()
    if (text == null && path == null) return
    captureChannel.invokeMethod("capture", mapOf(
      "source" to "share_sheet",
      "text" to text,
      "url" to url,
      "path" to path,
    ))
  }
}
