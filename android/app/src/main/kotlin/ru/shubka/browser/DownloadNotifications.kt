package ru.shubka.browser

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat

/**
 * Уведомления о загрузках: прогресс во время скачивания и уведомление
 * «Скачано» по завершении. Нажатие на уведомление открывает экран загрузок.
 */
class DownloadNotifications(private val context: Context) {

    companion object {
        const val CHANNEL_PROGRESS = "shubka_downloads_progress"
        const val CHANNEL_DONE = "shubka_downloads"
        const val EXTRA_OPEN_DOWNLOADS = "open_downloads"
    }

    private val manager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val progress = NotificationChannel(
            CHANNEL_PROGRESS,
            "Загрузка файлов",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Прогресс скачивания файлов"
            setShowBadge(false)
        }
        val done = NotificationChannel(
            CHANNEL_DONE,
            "Загрузки завершены",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Уведомления о скачанных файлах"
        }
        manager.createNotificationChannel(progress)
        manager.createNotificationChannel(done)
    }

    private fun idFor(downloadId: String): Int = downloadId.hashCode()

    private fun openAppIntent(): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_OPEN_DOWNLOADS, true)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, 1001, intent, flags)
    }

    fun progress(downloadId: String, fileName: String, received: Long, total: Long) {
        ensureChannels()
        val percent = if (total > 0) ((received * 100) / total).toInt().coerceIn(0, 100) else 0
        val builder = NotificationCompat.Builder(context, CHANNEL_PROGRESS)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle("Скачивается файл")
            .setContentText(fileName)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openAppIntent())
        if (total > 0) {
            builder.setProgress(100, percent, false)
        } else {
            builder.setProgress(0, 0, true)
        }
        manager.notify(idFor(downloadId), builder.build())
    }

    fun complete(downloadId: String, fileName: String) {
        ensureChannels()
        val builder = NotificationCompat.Builder(context, CHANNEL_DONE)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle("Скачано")
            .setContentText(fileName)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(openAppIntent())
        manager.notify(idFor(downloadId), builder.build())
    }

    fun failed(downloadId: String, fileName: String) {
        ensureChannels()
        val builder = NotificationCompat.Builder(context, CHANNEL_DONE)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setContentTitle("Не удалось скачать")
            .setContentText(fileName)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(openAppIntent())
        manager.notify(idFor(downloadId), builder.build())
    }

    fun cancel(downloadId: String) {
        manager.cancel(idFor(downloadId))
    }
}
