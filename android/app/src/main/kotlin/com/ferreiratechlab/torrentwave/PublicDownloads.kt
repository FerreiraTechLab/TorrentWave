package com.ferreiratechlab.torrentwave

import android.content.Context
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Pasta Downloads do aparelho e o índice que galeria e players consultam. */
object PublicDownloads {
    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "torrentwave/downloads").setMethodCallHandler { call, result ->
            when (call.method) {
                "directory" -> result.success(directory())
                "index" -> {
                    val paths = call.arguments<List<String>>()!!
                    MediaScannerConnection.scanFile(context, paths.toTypedArray(), null, null)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * `null` antes do Android 11: só a partir dele um app grava ali por caminho
     * comum, que é o que o libtorrent usa, sem pedir permissão.
     */
    private fun directory(): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        @Suppress("DEPRECATION")
        return Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS).path
    }
}
