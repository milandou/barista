package com.example.barista_livreur

import android.media.RingtoneManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Sonnerie de notification choisie par l'utilisateur, à chaque commande.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "barista_livreur/alerte")
            .setMethodCallHandler { appel, resultat ->
                if (appel.method == "sonner") {
                    val son = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                    RingtoneManager.getRingtone(applicationContext, son)?.play()
                    resultat.success(null)
                } else {
                    resultat.notImplemented()
                }
            }
    }
}
