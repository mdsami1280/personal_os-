package com.samyak.plos

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Bridges Android intents used for the "device automation without
 * accessibility abuse" strategy: open apps, prefill drafts in the target
 * messaging app, hand a UPI intent to a PSP.
 */
class IntentsBridge(private val activity: FragmentActivity) : MethodChannel.MethodCallHandler {

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plos/intents").setMethodCallHandler(this)
    }

    override fun onMethodCall(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        try {
            when (call.method) {
                "openWhatsApp" -> {
                    val phone = call.argument<String>("phone")!!
                    val body = call.argument<String>("body") ?: ""
                    val uri = Uri.parse("https://wa.me/$phone?text=" + Uri.encode(body))
                    val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(null)
                }
                "openSms" -> {
                    val phone = call.argument<String>("phone")!!
                    val body = call.argument<String>("body") ?: ""
                    val uri = Uri.parse("smsto:$phone")
                    val intent = Intent(Intent.ACTION_SENDTO, uri).apply {
                        putExtra("sms_body", body)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(null)
                }
                "openEmail" -> {
                    val to = call.argument<String>("to")!!
                    val subject = call.argument<String>("subject") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    val uri = Uri.parse(
                        "mailto:" + Uri.encode(to) +
                            "?subject=" + Uri.encode(subject) +
                            "&body=" + Uri.encode(body),
                    )
                    val intent = Intent(Intent.ACTION_SENDTO, uri).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(null)
                }
                "openUpi" -> {
                    val pa = call.argument<String>("pa")!!
                    val am = call.argument<String>("am")!!
                    val tn = call.argument<String>("tn") ?: ""
                    val uri = Uri.Builder()
                        .scheme("upi")
                        .authority("pay")
                        .appendQueryParameter("pa", pa)
                        .appendQueryParameter("am", am)
                        .appendQueryParameter("tn", tn)
                        .appendQueryParameter("cu", "INR")
                        .build()
                    val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    val chooser = Intent.createChooser(intent, "Pay with")
                    chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    activity.startActivity(chooser)
                    result.success(null)
                }
                "openApp" -> {
                    val pkg = call.argument<String>("pkg")!!
                    val li = activity.packageManager.getLaunchIntentForPackage(pkg)
                    if (li == null) {
                        result.success(false)
                    } else {
                        li.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        activity.startActivity(li)
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Throwable) {
            result.error("INTENT_ERROR", e.message, null)
        }
    }
}
