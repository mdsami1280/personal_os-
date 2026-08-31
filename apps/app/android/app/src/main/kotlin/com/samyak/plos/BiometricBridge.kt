package com.samyak.plos

import android.util.Log
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * BiometricPrompt bridge. STRONG-class only for the app unlock; STRONG or
 * WEAK plus device credential permitted for vault re-authentication where
 * the user requested it.
 */
class BiometricBridge(private val activity: FragmentActivity) : MethodChannel.MethodCallHandler {

    private val tag = "PLOS/Biometric"

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plos/biometric").setMethodCallHandler(this)
    }

    override fun onMethodCall(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "capability" -> {
                val bm = BiometricManager.from(activity)
                val strength = when (bm.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)) {
                    BiometricManager.BIOMETRIC_SUCCESS -> "strong"
                    else -> when (bm.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK)) {
                        BiometricManager.BIOMETRIC_SUCCESS -> "weak"
                        else -> "none"
                    }
                }
                val hasStrongBox = activity.packageManager.hasSystemFeature(
                    android.content.pm.PackageManager.FEATURE_STRONGBOX_KEYSTORE
                )
                result.success(mapOf("strength" to strength, "strongbox" to hasStrongBox))
            }
            "authenticate" -> {
                val purpose = call.argument<String>("purpose") ?: "Unlock Personal Life OS"
                val allowDeviceCredential = call.argument<Boolean>("allowDeviceCredential") ?: true
                val executor = ContextCompat.getMainExecutor(activity)
                val prompt = BiometricPrompt(
                    activity,
                    executor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(res: BiometricPrompt.AuthenticationResult) {
                            result.success(true)
                        }
                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                            Log.w(tag, "auth error $errorCode $errString")
                            result.success(false)
                        }
                        override fun onAuthenticationFailed() {
                            // Called on a wrong finger; the prompt stays. Do not
                            // deliver the Dart result here.
                        }
                    },
                )
                val builder = BiometricPrompt.PromptInfo.Builder()
                    .setTitle("Personal Life OS")
                    .setSubtitle(purpose)
                    .setConfirmationRequired(false)
                if (allowDeviceCredential) {
                    builder.setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG or
                            BiometricManager.Authenticators.DEVICE_CREDENTIAL,
                    )
                } else {
                    builder.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
                    builder.setNegativeButtonText("Cancel")
                }
                prompt.authenticate(builder.build())
            }
            else -> result.notImplemented()
        }
    }
}
