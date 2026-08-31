package com.samyak.plos

import android.content.Context
import androidx.security.crypto.EncryptedFile
import androidx.security.crypto.MasterKeys
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Vault file cipher backed by Jetpack Security EncryptedFile (StreamingAEAD).
 * The master key is Keystore-backed AES-256-GCM.
 */
class VaultCipherBridge(private val ctx: Context) : MethodChannel.MethodCallHandler {

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plos/vault_cipher").setMethodCallHandler(this)
    }

    private fun openEncrypted(path: String): EncryptedFile {
        val masterKeyAlias = MasterKeys.getOrCreate(MasterKeys.AES256_GCM_SPEC)
        return EncryptedFile.Builder(
            File(path),
            ctx,
            masterKeyAlias,
            EncryptedFile.FileEncryptionScheme.AES256_GCM_HKDF_4KB,
        ).build()
    }

    override fun onMethodCall(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result,
    ) {
        try {
            when (call.method) {
                "encrypt" -> {
                    val path = call.argument<String>("path")!!
                    val bytes = call.argument<ByteArray>("bytes")!!
                    // EncryptedFile refuses to overwrite; delete first if present.
                    val f = File(path)
                    if (f.exists()) f.delete()
                    val ef = openEncrypted(path)
                    ef.openFileOutput().use { it.write(bytes); it.flush() }
                    result.success(null)
                }
                "decrypt" -> {
                    val path = call.argument<String>("path")!!
                    val ef = openEncrypted(path)
                    val out = ef.openFileInput().use { it.readBytes() }
                    result.success(out)
                }
                else -> result.notImplemented()
            }
        } catch (e: Throwable) {
            result.error("VAULT_ERROR", e.message, null)
        }
    }
}
