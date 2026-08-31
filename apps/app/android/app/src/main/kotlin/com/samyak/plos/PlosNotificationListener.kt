package com.samyak.plos

import android.app.Notification
import android.content.Intent
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

/**
 * NotificationListenerService. When the user grants access in Settings, this
 * service captures every posted notification. We forward the minimum
 * necessary fields to Dart via an EventChannel; the intake classifier decides
 * what to persist.
 *
 * SILENT NOTIFICATION SAFETY: we NEVER dismiss or modify other apps'
 * notifications — that would be an unacceptable surprise. We only read.
 */
class PlosNotificationListener : NotificationListenerService() {

    private val tag = "PLOS/NotifListener"

    override fun onListenerConnected() {
        super.onListenerConnected()
        Log.i(tag, "connected")
        connectedRef = this
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        connectedRef = null
        Log.i(tag, "disconnected")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val extras = sbn.notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
            ?: extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()

        val payload = mapOf(
            "package" to sbn.packageName,
            "title" to title,
            "content" to text,
            "posted_at" to sbn.postTime,
            "raw_hash" to hash("${sbn.packageName}|$title|$text|${sbn.postTime}"),
        )
        sink?.success(payload)
    }

    private fun hash(s: String): String {
        val md = MessageDigest.getInstance("SHA-256")
        val b = md.digest(s.toByteArray(Charsets.UTF_8))
        return b.joinToString("") { "%02x".format(it) }
    }

    companion object {
        @JvmStatic var sink: EventChannel.EventSink? = null
        @JvmStatic var connectedRef: PlosNotificationListener? = null
    }
}

/**
 * MethodChannel host for isEnabled/openSettings and the EventChannel that
 * streams notification events.
 */
class NotificationListenerHost(private val activity: androidx.fragment.app.FragmentActivity) {

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plos/notification_listener").setMethodCallHandler { call, result ->
            when (call.method) {
                "isEnabled" -> {
                    val enabled = Settings.Secure.getString(
                        activity.contentResolver,
                        "enabled_notification_listeners",
                    )?.contains(activity.packageName) == true
                    result.success(enabled)
                }
                "openSettings" -> {
                    activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "plos/notification_listener/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, events: EventChannel.EventSink) {
                    PlosNotificationListener.sink = events
                }
                override fun onCancel(args: Any?) {
                    PlosNotificationListener.sink = null
                }
            },
        )
    }
}
