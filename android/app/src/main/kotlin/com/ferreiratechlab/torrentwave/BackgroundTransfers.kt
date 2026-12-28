package com.ferreiratechlab.torrentwave

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Liga o motor Flutter, que dura o processo inteiro, ao [TransferService]. */
object BackgroundTransfers {
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var wifi: WifiMonitor? = null

    /** Tela visível no momento, se houver. */
    var activity: MainActivity? = null

    fun engine(context: Context): FlutterEngine = engine ?: FlutterEngine(context).also {
        engine = it
        channel = MethodChannel(it.dartExecutor, "torrentwave/background").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> result.success(
                        update(
                            context,
                            TransferService.Status(
                                title = call.argument<String>("title")!!,
                                text = call.argument<String>("text")!!,
                                progress = call.argument<Int>("progress")!!,
                                waiting = call.argument<Boolean>("waiting")!!,
                            ),
                        ),
                    )
                    "stop" -> {
                        TransferService.stop()
                        result.success(null)
                    }
                    "watchWifi" -> {
                        val monitor = wifi ?: WifiMonitor(context) { onWifi ->
                            channel?.invokeMethod("wifiChanged", onWifi)
                        }.also { created -> wifi = created }
                        result.success(monitor.start())
                    }
                    else -> result.notImplemented()
                }
            }
        }
        IncomingLinks.attach(it.dartExecutor)
        PublicDownloads.attach(context, it.dartExecutor)
        it.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
    }

    fun pauseAll() {
        channel?.invokeMethod("pauseAll", null)
    }

    fun saveProgress() {
        channel?.invokeMethod("saveProgress", null)
    }

    /** Devolve `false` se o serviço não pôde ser iniciado agora. */
    private fun update(context: Context, status: TransferService.Status): Boolean {
        // O Android só deixa iniciar o serviço com o app visível.
        val visible = activity
        if (!TransferService.isActive && visible == null) return false
        if (!TransferService.isActive) visible?.askNotificationPermission()
        return TransferService.update(context, status)
    }
}
