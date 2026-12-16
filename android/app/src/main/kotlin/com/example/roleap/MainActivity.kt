package com.example.roleap

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!BuildConfig.DEBUG || BuildConfig.ROLEAP_DEV_TARGET.isEmpty()) return

        // Canal interne entre Android et Dart. Aucun lien entrant ni autre
        // application ne peut choisir la cible en passant des arguments.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "roleap/dev-config")
            .setMethodCallHandler { call, result ->
                if (call.method == "read") {
                    result.success(mapOf(
                        "target" to BuildConfig.ROLEAP_DEV_TARGET,
                        "publishableKey" to BuildConfig.ROLEAP_DEV_KEY,
                    ))
                } else {
                    result.notImplemented()
                }
            }
    }
}
