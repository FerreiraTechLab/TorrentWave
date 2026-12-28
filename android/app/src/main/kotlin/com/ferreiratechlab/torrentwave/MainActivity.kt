package com.ferreiratechlab.torrentwave

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    // O motor pertence ao processo, não à tela: assim os downloads continuam
    // quando o usuário fecha o app pelos recentes.
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        BackgroundTransfers.engine(context.applicationContext)

    override fun shouldDestroyEngineWithHost() = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) IncomingLinks.receive(this, intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        IncomingLinks.receive(this, intent)
    }

    override fun onStart() {
        super.onStart()
        BackgroundTransfers.activity = this
    }

    override fun onStop() {
        if (BackgroundTransfers.activity === this) BackgroundTransfers.activity = null
        super.onStop()
    }

    /** Sem a permissão o download continua, só que sem notificação visível. */
    fun askNotificationPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val permission = Manifest.permission.POST_NOTIFICATIONS
        if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(permission), 1)
        }
    }
}
