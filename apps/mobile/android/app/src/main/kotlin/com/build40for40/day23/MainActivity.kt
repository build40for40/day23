package com.build40for40.day23

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.nfc.NfcAdapter
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Shows over the lock screen when a reminder brings it there, or all the time
 * when the family has switched that on, and tells Flutter whether the phone
 * is locked so that only Done is reachable then. Also hands Dart the sticker
 * link and tag id that opened the app, and any that reopens it.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var stickers: MethodChannel? = null
    private var launchLink: Map<String, String?>? = null

    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> send(true)
                Intent.ACTION_USER_PRESENT -> {
                    overLock(alwaysOn(), wake = false)
                    send(false)
                }
                else -> send(locked())
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        if (alwaysOn()) overLock(true, wake = false)
        fromReminder(intent)
        if (savedInstanceState == null) launchLink = stickerLink(intent)
        super.onCreate(savedInstanceState)
        LockScreenService.sync(this)
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(screen, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(screen, filter)
        }
    }

    override fun onNewIntent(intent: Intent) {
        fromReminder(intent)
        super.onNewIntent(intent)
        stickerLink(intent)?.let { stickers?.invokeMethod("link", it) }
    }

    override fun onStart() {
        super.onStart()
        showing = true
    }

    override fun onStop() {
        showing = false
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        send(locked())
    }

    override fun onDestroy() {
        unregisterReceiver(screen)
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "day23/lock").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "isLocked" -> result.success(locked())
                    "alwaysOn" -> result.success(alwaysOn())
                    "setAlwaysOn" -> {
                        val on = call.arguments as Boolean
                        LockScreenService.setAlwaysOn(this@MainActivity, on)
                        overLock(on, wake = false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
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

    private fun locked() = keyguard.isKeyguardLocked

    private fun send(locked: Boolean) {
        channel?.invokeMethod("locked", locked)
    }

    private fun alwaysOn() = LockScreenService.alwaysOn(this)

    // A reminder lights the screen. The always-on view waits for the person
    // to wake the phone themselves.
    private fun fromReminder(intent: Intent?) {
        when (intent?.action) {
            "SELECT_NOTIFICATION" -> if (locked()) overLock(true, wake = true)
            LockScreenService.ACTION_LOCK_SCREEN -> {
                overLock(true, wake = false)
                getSystemService(NotificationManager::class.java).cancel(LockScreenService.LAUNCH_ID)
            }
        }
    }

    private fun stickerLink(intent: Intent?): Map<String, String?>? {
        if (intent?.action != NfcAdapter.ACTION_NDEF_DISCOVERED) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val id = intent.getByteArrayExtra(NfcAdapter.EXTRA_ID)?.joinToString("") { "%02x".format(it) }
        return mapOf("link" to intent.dataString, "id" to id)
    }

    private fun overLock(on: Boolean, wake: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on && wake)
        } else {
            @Suppress("DEPRECATION")
            val show = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED
            @Suppress("DEPRECATION")
            val turnOn = WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(show) else window.clearFlags(show)
            if (on && wake) window.addFlags(turnOn) else window.clearFlags(turnOn)
        }
    }

    companion object {
        /** Whether this screen is the one on show, so the lock screen view isn't sent for twice. */
        @Volatile
        var showing = false
    }
}
