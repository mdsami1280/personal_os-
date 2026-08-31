package com.samyak.plos

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * A minimal foreground service so aggressive OEM battery optimisers do not
 * kill the intake pipeline. Displays a low-priority persistent notification
 * describing exactly what the service does.
 */
class IntakeForegroundService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val chId = "plos_intake"
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(chId) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        chId,
                        "Intake",
                        NotificationManager.IMPORTANCE_MIN,
                    ).apply {
                        description = "Keeps the assistant listening to your notifications."
                    },
                )
            }
        }
        val notif: Notification = NotificationCompat.Builder(this, chId)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentTitle("Personal Life OS is watching your notifications")
            .setContentText("Nothing leaves your device.")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setOngoing(true)
            .build()
        startForeground(1, notif)
        return START_STICKY
    }

    companion object {
        fun start(ctx: Context) {
            val i = Intent(ctx, IntakeForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                ctx.startForegroundService(i)
            } else {
                ctx.startService(i)
            }
        }
    }
}
