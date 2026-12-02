package com.build40for40.day23

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Keeps the app's one-thing screen on the lock screen all day. Each time the
 * locked phone is woken it puts the app in front, so the next thing is what
 * shows. On unless the family switches "always on the lock screen" off.
 */
class LockScreenService : Service() {
    private val screenOn = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val locked = getSystemService(KeyguardManager::class.java).isKeyguardLocked
            if (locked && !MainActivity.showing) bringToLockScreen()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(KEEPER_CHANNEL, "On the lock screen", NotificationManager.IMPORTANCE_MIN).apply {
                description = "Keeps the next thing showing on the lock screen"
                setShowBadge(false)
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(LAUNCH_CHANNEL, "Showing on the lock screen", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "Puts the next thing back on the lock screen when the screen goes off"
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            },
        )
        val keeper = Notification.Builder(this, KEEPER_CHANNEL)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Showing on the lock screen")
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(KEEPER_ID, keeper, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(KEEPER_ID, keeper)
        }
        registerReceiver(screenOn, IntentFilter(Intent.ACTION_SCREEN_ON))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!alwaysOn(this)) stopSelf()
        return START_STICKY
    }

    override fun onDestroy() {
        unregisterReceiver(screenOn)
        getSystemService(NotificationManager::class.java).cancel(LAUNCH_ID)
        super.onDestroy()
    }

    // An app in the background may not open its own screen. A full screen
    // notification is the way Android allows it while the phone is locked.
    // Sent as the screen comes on, never as it goes off, where it would
    // wake the phone straight back up.
    private fun bringToLockScreen() {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java)
                .setAction(ACTION_LOCK_SCREEN)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val launch = Notification.Builder(this, LAUNCH_CHANNEL)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("What's next")
            .setCategory(Notification.CATEGORY_ALARM)
            .setFullScreenIntent(open, true)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        getSystemService(NotificationManager::class.java).notify(LAUNCH_ID, launch)
    }

    companion object {
        const val ACTION_LOCK_SCREEN = "com.build40for40.day23.LOCK_SCREEN"
        const val LAUNCH_ID = 9101
        private const val KEEPER_ID = 9100
        private const val KEEPER_CHANNEL = "day23_lock_keeper"
        private const val LAUNCH_CHANNEL = "day23_lock_launch"
        private const val PREFS = "day23"
        private const val ALWAYS_ON = "always_on_lock"

        fun alwaysOn(context: Context) =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(ALWAYS_ON, true)

        fun setAlwaysOn(context: Context, on: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(ALWAYS_ON, on).apply()
            sync(context)
        }

        /** Starts or stops the service to match what the family chose. */
        fun sync(context: Context) {
            val service = Intent(context, LockScreenService::class.java)
            if (alwaysOn(context)) context.startForegroundService(service) else context.stopService(service)
        }
    }
}

/** Puts the lock screen view back after the phone restarts or the app updates. */
class LockScreenBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = LockScreenService.sync(context)
}
