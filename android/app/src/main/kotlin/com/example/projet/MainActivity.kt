package com.example.projet

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /**
     * Icône de l'appli. Chaque icône est un « alias » de l'activité principale (voir AndroidManifest.xml) ;
     * un seul est activé à la fois. Pour les abonnés Woof+, l'icône prend le chien qu'ils ont choisi.
     */
    private val iconIds = listOf("default", "milo", "luna", "oscar", "nougat", "reglisse", "cannelle")

    private fun alias(id: String) =
        ComponentName(packageName, "$packageName.Icon${id.replaceFirstChar { it.uppercase() }}")

    private fun setIcon(id: String) {
        if (id !in iconIds) return
        val pm = packageManager
        // On active la nouvelle icône d'abord : il y en a toujours au moins une d'activée.
        pm.setComponentEnabledSetting(alias(id), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
        for (other in iconIds) {
            if (other != id) {
                pm.setComponentEnabledSetting(
                    alias(other), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
            }
        }
    }

    private var pendingIcon: String? = null

    override fun onStop() {
        pendingIcon?.let {
            pendingIcon = null
            setIcon(it)
        }
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "woof/launcher_icon").setMethodCallHandler { call, result ->
            when (call.method) {
                "set" -> {
                    // Mémorisé ici, appliqué dans onStop() : plus fiable que d'attendre un signal de Flutter
                    // au moment où l'appli part en arrière-plan.
                    pendingIcon = call.argument<String>("id") ?: "default"
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
