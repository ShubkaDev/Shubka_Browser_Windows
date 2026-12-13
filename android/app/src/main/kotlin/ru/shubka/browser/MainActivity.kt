package ru.shubka.browser

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "ru.shubka.browser/system"
    private val autofillChannelName = "ru.shubka.browser/autofill"
    private val downloadsChannelName = "ru.shubka.browser/downloads"

    private var downloadsChannel: MethodChannel? = null
    private var systemChannel: MethodChannel? = null
    private var pendingOpenDownloads = false
    private var pendingUrl: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val notifications = DownloadNotifications(this)
        notifications.ensureChannels()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadsChannelName)
            .also { downloadsChannel = it }
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "progress" -> {
                        val args = call.arguments as? Map<*, *>
                        if (args != null) {
                            notifications.progress(
                                downloadId = args["id"] as? String ?: "",
                                fileName = args["name"] as? String ?: "Файл",
                                received = (args["received"] as? Number)?.toLong() ?: 0L,
                                total = (args["total"] as? Number)?.toLong() ?: 0L,
                            )
                        }
                        result.success(true)
                    }
                    "complete" -> {
                        val args = call.arguments as? Map<*, *>
                        notifications.complete(
                            downloadId = args?.get("id") as? String ?: "",
                            fileName = args?.get("name") as? String ?: "Файл",
                        )
                        result.success(true)
                    }
                    "failed" -> {
                        val args = call.arguments as? Map<*, *>
                        notifications.failed(
                            downloadId = args?.get("id") as? String ?: "",
                            fileName = args?.get("name") as? String ?: "Файл",
                        )
                        result.success(true)
                    }
                    "cancel" -> {
                        notifications.cancel(call.arguments as? String ?: "")
                        result.success(true)
                    }
                    "requestPermission" -> {
                        result.success(requestNotificationPermission())
                    }
                    else -> result.notImplemented()
                }
            }

        // Если приложение запущено из уведомления о скачивании — открываем экран загрузок
        if (pendingOpenDownloads) {
            pendingOpenDownloads = false
            downloadsChannel?.invokeMethod("openDownloads", null)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .also { systemChannel = it }
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openDefaultApps" -> result.success(openDefaultAppsSettings())
                    "openAutofillSettings" -> result.success(openAutofillSettings())
                    "getLaunchUrl" -> result.success(takeLaunchUrl())
                    else -> result.notImplemented()
                }
            }

        val repo = AutofillRepository(this)
        val pending = PendingRepository(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, autofillChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listLogins" -> result.success(listLogins(repo))
                    "upsertLogin" -> {
                        val data = call.arguments as? Map<*, *> ?: return@setMethodCallHandler
                        upsertLogin(repo, data)
                        result.success(true)
                    }
                    "deleteLogin" -> {
                        val id = call.arguments as? String ?: return@setMethodCallHandler
                        result.success(repo.delete(id))
                    }
                    "clearAll" -> {
                        repo.clearAll()
                        result.success(true)
                    }
                    "listPending" -> result.success(
                        pending.list().map { record ->
                            mapOf(
                                "id" to record.id,
                                "domain" to record.domain,
                                "username" to record.username,
                                "password" to record.password,
                                "title" to record.title,
                            )
                        },
                    )
                    "upsertPending" -> {
                        val data = call.arguments as? Map<*, *> ?: return@setMethodCallHandler
                        val username = data["username"] as? String ?: ""
                        val password = data["password"] as? String ?: ""
                        if (password.isNotEmpty()) {
                            val record = PendingRepository.LoginRecord(
                                id = (data["id"] as? String ?: "").ifEmpty {
                                    System.currentTimeMillis().toString()
                                },
                                domain = data["domain"] as? String ?: "",
                                username = username,
                                password = password,
                                title = (data["title"] as? String ?: "").ifEmpty { username },
                            )
                            pending.upsert(record)
                            // Дублируем в зеркало автозаполнения, чтобы пароль
                            // можно было использовать сразу, пока хранилище закрыто.
                            repo.upsert(
                                AutofillRepository.LoginRecord(
                                    id = record.id,
                                    domain = record.domain,
                                    username = record.username,
                                    password = record.password,
                                    title = record.title,
                                ),
                            )
                        }
                        result.success(true)
                    }
                    "clearPending" -> {
                        pending.clearAll()
                        result.success(true)
                    }
                    "deletePending" -> {
                        val id = call.arguments as? String ?: return@setMethodCallHandler
                        result.success(pending.delete(id))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun listLogins(repo: AutofillRepository): List<Map<String, String>> {
        return repo.list().map { record ->
            mapOf(
                "id" to record.id,
                "domain" to record.domain,
                "username" to record.username,
                "password" to record.password,
                "title" to record.title,
            )
        }
    }

    private fun upsertLogin(repo: AutofillRepository, data: Map<*, *>) {
        val id = data["id"] as? String ?: ""
        val domain = data["domain"] as? String ?: ""
        val username = data["username"] as? String ?: ""
        val password = data["password"] as? String ?: ""
        val title = data["title"] as? String ?: ""
        repo.upsert(
            AutofillRepository.LoginRecord(
                id = id.ifEmpty { System.currentTimeMillis().toString() },
                domain = domain,
                username = username,
                password = password,
                title = title.ifEmpty { username },
            ),
        )
    }

    private fun openDefaultAppsSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)
            } else {
                Intent(Settings.ACTION_SETTINGS)
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun openAutofillSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE)
            intent.data = Uri.parse("package:$packageName")
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            openDefaultAppsSettings()
        }
    }

    private fun requestNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                9001,
            )
        }
        return granted
    }

    private fun handleOpenDownloadsIntent(intent: Intent?) {
        val wants = intent?.getBooleanExtra(
            DownloadNotifications.EXTRA_OPEN_DOWNLOADS,
            false,
        ) ?: false
        if (!wants) return
        intent?.removeExtra(DownloadNotifications.EXTRA_OPEN_DOWNLOADS)
        val channel = downloadsChannel
        if (channel != null) {
            channel.invokeMethod("openDownloads", null)
        } else {
            pendingOpenDownloads = true
        }
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        pendingUrl = extractWebUrl(intent)
        handleOpenDownloadsIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val url = extractWebUrl(intent)
        if (url != null) {
            systemChannel?.invokeMethod("openUrl", url)
        }
        handleOpenDownloadsIntent(intent)
    }

    private fun extractWebUrl(intent: Intent?): String? {
        val data = intent?.dataString ?: return null
        return when {
            data.startsWith("http://") || data.startsWith("https://") -> data
            else -> null
        }
    }

    private fun takeLaunchUrl(): String? {
        val url = pendingUrl
        pendingUrl = null
        return url
    }
}