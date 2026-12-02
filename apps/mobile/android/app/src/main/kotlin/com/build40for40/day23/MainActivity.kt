package com.build40for40.day23

import android.content.Intent
import android.nfc.NfcAdapter
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Hands Dart the sticker link that opened the app, and any that reopens it. */
class MainActivity : FlutterActivity() {
    private var stickers: MethodChannel? = null
    private var launchLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) launchLink = stickerLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        stickers = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "day23/stickers").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "launchLink") {
                    result.success(launchLink)
                    launchLink = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        stickerLink(intent)?.let { stickers?.invokeMethod("link", it) }
    }

    private fun stickerLink(intent: Intent?): String? {
        if (intent?.action != NfcAdapter.ACTION_NDEF_DISCOVERED) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.dataString
    }
}
