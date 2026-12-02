package com.build40for40.day23

import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Shows over the lock screen only when a reminder brings it there, and tells
 * Flutter whether the phone is locked so that only Done is reachable then.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> send(true)
                Intent.ACTION_USER_PRESENT -> {
                    overLock(false)
                    send(false)
                }
                else -> send(locked())
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        fromReminder(intent)
        super.onCreate(savedInstanceState)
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
                if (call.method == "isLocked") result.success(locked()) else result.notImplemented()
            }
        }
    }

    private fun locked() = keyguard.isKeyguardLocked

    private fun send(locked: Boolean) {
        channel?.invokeMethod("locked", locked)
    }

    private fun fromReminder(intent: Intent?) {
        if (intent?.action == "SELECT_NOTIFICATION" && locked()) overLock(true)
    }

    private fun overLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }
}
