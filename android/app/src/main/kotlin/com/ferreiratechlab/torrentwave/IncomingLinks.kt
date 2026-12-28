package com.ferreiratechlab.torrentwave

import android.app.Activity
import android.content.Intent
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import kotlin.concurrent.thread

/**
 * Guarda o link magnet (String) ou o arquivo .torrent (ByteArray) aberto por
 * outro app até o Dart buscá-lo.
 *
 * O aviso `linkAvailable` pode se perder se o Dart ainda estiver iniciando;
 * por isso ele também chama `takeLink` assim que fica pronto.
 */
object IncomingLinks {
    private const val MAX_TORRENT_BYTES = 32 * 1024 * 1024

    private var pending: Any? = null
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

    fun receive(activity: Activity, intent: Intent) {
        if (intent.action != Intent.ACTION_VIEW) return
        // Reabrir pelos recentes repete o intent original: o link já foi tratado.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val uri = intent.data ?: return
        if (uri.scheme != "content") return deliver(uri.toString())

        // O arquivo pode vir da nuvem: ler na thread principal travaria a tela.
        thread {
            val bytes = try {
                activity.contentResolver.openInputStream(uri)?.use { input ->
                    input.readNBytesCompat(MAX_TORRENT_BYTES + 1)
                }?.takeIf { it.size <= MAX_TORRENT_BYTES }
            } catch (_: IOException) {
                null
            } catch (_: SecurityException) {
                null
            }
            activity.runOnUiThread {
                if (bytes != null) {
                    deliver(bytes)
                } else {
                    Toast.makeText(activity, "Não foi possível abrir o arquivo", Toast.LENGTH_LONG)
                        .show()
                }
            }
        }
    }

    private fun deliver(item: Any) {
        pending = item
        channel?.invokeMethod("linkAvailable", null)
    }

    /** `InputStream.readNBytes` só existe a partir do Android 13. */
    private fun InputStream.readNBytesCompat(limit: Int): ByteArray {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (out.size() < limit) {
            val read = read(buffer, 0, minOf(buffer.size, limit - out.size()))
            if (read < 0) break
            out.write(buffer, 0, read)
        }
        return out.toByteArray()
    }
}
