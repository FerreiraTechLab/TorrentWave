package com.ferreiratechlab.torrentwave

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Guarda o link magnet aberto por outro app até o Dart buscá-lo.
 *
 * O aviso `linkAvailable` pode se perder se o Dart ainda estiver iniciando;
 * por isso ele também chama `takeLink` assim que fica pronto.
 */
object IncomingLinks {
    private var pending: String? = null
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "torrentwave/links").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "takeLink") {
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    fun receive(intent: Intent) {
        if (intent.action != Intent.ACTION_VIEW) return
        // Reabrir pelos recentes repete o intent original: o link já foi tratado.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        pending = intent.dataString ?: return
        channel?.invokeMethod("linkAvailable", null)
    }
}
