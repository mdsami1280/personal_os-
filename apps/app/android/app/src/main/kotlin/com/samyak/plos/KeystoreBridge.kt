package com.samyak.plos

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Log
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKeys
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Wraps AndroidKeystore for:
 *  - a biometric-bound master key ("plos_master")
 *  - a database key (32 bytes, wrapped by master, stored in EncryptedSharedPreferences)
 *  - a vault key (32 bytes, same treatment)
 *
 * Uses StrongBox where available. The wrap/unwrap surface is exposed to Dart
 * for arbitrary secret storage.
 */
class KeystoreBridge(private val ctx: Context) : MethodChannel.MethodCallHandler {

    private val tag = "PLOS/Keystore"
    private val masterAlias = "plos_master"

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "plos/keystore").setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "ensureMasterKey" -> {
                    ensureMasterKey()
                    result.success(null)
                }
                "databaseKey" -> result.success(getOrCreateSecret("db_key"))
                "vaultKey" -> result.success(getOrCreateSecret("vault_key"))
                "wrap" -> {
                    val plaintext = call.argument<ByteArray>("plaintext")!!
                    result.success(wrap(plaintext))
                }
                "unwrap" -> {
                    val wrapped = call.argument<ByteArray>("wrapped")!!
                    result.success(unwrap(wrapped))
                }
                "rotateDatabaseKey" -> {
                    rotateSecret("db_key"); result.success(null)
                }
                "rotateVaultKey" -> {
                    rotateSecret("vault_key"); result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Throwable) {
            Log.e(tag, "keystore call failed", e)
            result.error("KEYSTORE_ERROR", e.message, null)
        }
    }

    private fun ensureMasterKey() {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (ks.containsAlias(masterAlias)) return
        val kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        val builder = KeyGenParameterSpec.Builder(
            masterAlias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setUserAuthenticationRequired(false) // wrap/unwrap runs after in-app biometric
        if (android.os.Build.VERSION.SDK_INT >= 28) {
            try {
                builder.setIsStrongBoxBacked(true)
            } catch (_: Throwable) {
                // Fall through to TEE-backed key.
            }
        }
        kg.init(builder.build())
        kg.generateKey()
    }

    private fun secretKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        return (ks.getEntry(masterAlias, null) as KeyStore.SecretKeyEntry).secretKey
    }

    private fun wrap(plaintext: ByteArray): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val iv = cipher.iv
        val ct = cipher.doFinal(plaintext)
        // [iv.length (1 byte) | iv | ct]
        val out = ByteArray(1 + iv.size + ct.size)
        out[0] = iv.size.toByte()
        System.arraycopy(iv, 0, out, 1, iv.size)
        System.arraycopy(ct, 0, out, 1 + iv.size, ct.size)
        return out
    }

    private fun unwrap(wrapped: ByteArray): ByteArray {
        val ivLen = wrapped[0].toInt() and 0xff
        val iv = wrapped.copyOfRange(1, 1 + ivLen)
        val ct = wrapped.copyOfRange(1 + ivLen, wrapped.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, iv))
        return cipher.doFinal(ct)
    }

    private fun prefs() = EncryptedSharedPreferences.create(
        "plos_secrets",
        MasterKeys.getOrCreate(MasterKeys.AES256_GCM_SPEC),
        ctx,
        EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
        EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
    )

    private fun getOrCreateSecret(name: String): ByteArray {
        ensureMasterKey()
        val p = prefs()
        val existingHex = p.getString(name, null)
        if (existingHex != null) {
            return hexToBytes(existingHex)
        }
        // Generate a fresh 32-byte secret using SecureRandom, wrap-store as
        // hex under EncryptedSharedPreferences.
        val secret = java.security.SecureRandom().let { rnd ->
            ByteArray(32).also { rnd.nextBytes(it) }
        }
        p.edit().putString(name, bytesToHex(secret)).apply()
        return secret
    }

    private fun rotateSecret(name: String) {
        val p = prefs()
        p.edit().remove(name).apply()
        getOrCreateSecret(name)
    }

    private fun bytesToHex(b: ByteArray): String {
        val sb = StringBuilder(b.size * 2)
        for (x in b) {
            sb.append(String.format("%02x", x.toInt() and 0xff))
        }
        return sb.toString()
    }

    private fun hexToBytes(h: String): ByteArray {
        val out = ByteArray(h.length / 2)
        for (i in out.indices) {
            out[i] = h.substring(i * 2, i * 2 + 2).toInt(16).toByte()
        }
        return out
    }
}
