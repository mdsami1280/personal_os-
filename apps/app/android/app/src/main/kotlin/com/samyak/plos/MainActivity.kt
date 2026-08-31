package com.samyak.plos

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // FLAG_SECURE — blocks screenshots and screen-recording of vault
        // and expenses screens. Applied globally in phase 1; feature screens
        // that are safe to show may temporarily clear it.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        KeystoreBridge(this).register(messenger)
        BiometricBridge(this).register(messenger)
        VaultCipherBridge(this).register(messenger)
        IntentsBridge(this).register(messenger)
        NotificationListenerHost(this).register(messenger)
    }
}
