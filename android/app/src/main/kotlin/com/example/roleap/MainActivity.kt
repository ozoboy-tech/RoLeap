package com.example.roleap

import android.content.Intent
import android.net.Uri
import java.io.ByteArrayOutputStream
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingProof: MethodChannel.Result? = null
    private val proofRequest = 4712

    @Deprecated("Délégation au sélecteur de documents Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != proofRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingProof ?: return
        pendingProof = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        Thread {
            val bytes = runCatching { readProof(uri) }.getOrNull()
            runOnUiThread {
                if (bytes == null) result.error("proof", null, null)
                else result.success(bytes)
            }
        }.start()
    }

    private fun readProof(uri: Uri): ByteArray {
        require(uri.scheme == "content")
        val out = ByteArrayOutputStream()
        val chunk = ByteArray(16384)
        requireNotNull(contentResolver.openInputStream(uri)).use { input ->
            while (true) {
                val n = input.read(chunk)
                if (n < 0) break
                require(n > 0 && out.size() + n <= 8388608)
                out.write(chunk, 0, n)
            }
        }
        return out.toByteArray()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "roleap/proof")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "directory" -> result.success(noBackupFilesDir.absolutePath)
                    "choose" -> {
                        if (pendingProof != null) {
                            result.error("busy", null, null)
                            return@setMethodCallHandler
                        }
                        pendingProof = result
                        val request = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png"))
                            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(request, proofRequest)
                        } catch (_: Exception) {
                            pendingProof = null
                            result.error("picker", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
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
