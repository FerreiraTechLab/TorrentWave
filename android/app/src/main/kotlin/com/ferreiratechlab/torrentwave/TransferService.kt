package com.ferreiratechlab.torrentwave

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * Mantém o processo vivo enquanto há downloads.
 *
 * O trabalho em si acontece no motor Flutter; aqui ficam só a notificação e o
 * bloqueio que impede a CPU de dormir. Tudo roda na thread principal.
 */
class TransferService : Service() {
    /** [waiting]: há downloads, mas parados à espera de Wi-Fi. */
    data class Status(
        val title: String,
        val text: String,
        val progress: Int,
        val waiting: Boolean,
    )

    private lateinit var wakeLock: PowerManager.WakeLock

    override fun onCreate() {
        super.onCreate()
        instance = this
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "TorrentWave:downloads")
        wakeLock.setReferenceCounted(false)
        updateWakeLock()
        enterForeground()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_PAUSE) {
            BackgroundTransfers.pauseAll()
            return START_NOT_STICKY
        }
        // Todo startForegroundService exige uma chamada a startForeground.
        enterForeground()
        if (status == null) finish()
        return START_NOT_STICKY
    }

    /** O Android 15+ limita este tipo de serviço a 6 h por dia sem abrir o app. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        BackgroundTransfers.saveProgress()
        finish()
        notificationManager().notify(
            TIMEOUT_ID,
            builder()
                .setContentTitle("Downloads interrompidos pelo Android")
                .setContentText("Abra o TorrentWave para continuar.")
                .setAutoCancel(true)
                .build(),
        )
    }

    override fun onDestroy() {
        if (wakeLock.isHeld) wakeLock.release()
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun enterForeground() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notificationManager().createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Downloads em andamento",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
        notificationManager().cancel(TIMEOUT_ID)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                ONGOING_ID,
                notification(),
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(ONGOING_ID, notification())
        }
    }

    /** Esperando Wi-Fi não há o que fazer: deixa a CPU dormir. */
    private fun updateWakeLock() {
        if (status?.waiting == false) wakeLock.acquire() else wakeLock.release()
    }

    private fun finish() {
        status = null
        instance = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        }
        stopSelf()
    }

    private fun notification(): Notification {
        val current = status ?: Status("TorrentWave", "", -1, waiting = false)
        val pause = PendingIntent.getService(
            this,
            0,
            Intent(this, TransferService::class.java).setAction(ACTION_PAUSE),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return builder()
            .setContentTitle(current.title)
            .setContentText(current.text)
            .setProgress(100, current.progress.coerceAtLeast(0), current.progress < 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null, "Pausar tudo", pause).build())
            .build()
    }

    @Suppress("DEPRECATION")
    private fun builder(): Notification.Builder {
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(0xFF00798C.toInt())
            .setContentIntent(open)
    }

    private fun notificationManager() = getSystemService(NotificationManager::class.java)

    companion object {
        private const val CHANNEL_ID = "downloads"
        private const val ONGOING_ID = 1
        private const val TIMEOUT_ID = 2
        private const val ACTION_PAUSE = "pause"

        private var instance: TransferService? = null
        private var status: Status? = null

        val isActive get() = instance != null

        fun update(context: Context, newStatus: Status): Boolean {
            status = newStatus
            instance?.let {
                it.updateWakeLock()
                it.notificationManager().notify(ONGOING_ID, it.notification())
                return true
            }
            val intent = Intent(context, TransferService::class.java)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (e: IllegalStateException) {
                // ForegroundServiceStartNotAllowedException: tenta no próximo ciclo.
                Log.w("TorrentWave", "Serviço de download recusado", e)
                false
            }
        }

        fun stop() {
            // Se ainda estiver iniciando, onStartCommand vê o status nulo e encerra.
            status = null
            instance?.finish()
        }
    }
}
