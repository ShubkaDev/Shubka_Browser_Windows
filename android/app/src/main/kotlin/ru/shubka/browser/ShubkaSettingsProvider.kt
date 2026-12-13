package ru.shubka.browser

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import org.json.JSONObject

/**
 * Отдаёт лаунчеру выбранный в настройках поисковый движок, чтобы панель поиска
 * показывала тот же значок/название, что и Shubka Browser.
 *
 * Настройки браузера лежат в SharedPreferences Flutter (`FlutterSharedPreferences`)
 * под ключом `flutter.shubka.settings.v1` в виде JSON.
 */
class ShubkaSettingsProvider : ContentProvider() {

    override fun onCreate(): Boolean = true

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val engineKey = readEngineKey()
        val meta = ENGINES[engineKey] ?: ENGINES.getValue(DEFAULT_ENGINE)
        val cursor = MatrixCursor(COLUMNS)
        cursor.addRow(
            arrayOf<Any>(
                engineKey,
                meta.label,
                meta.letter,
                meta.color,
                meta.queryTemplate,
                meta.homeUrl,
            ),
        )
        return cursor
    }

    private fun readEngineKey(): String {
        val ctx = context ?: return DEFAULT_ENGINE
        val prefs = ctx.getSharedPreferences(PREFS_NAME, android.content.Context.MODE_PRIVATE)
        val raw = prefs.getString(SETTINGS_KEY, null) ?: return DEFAULT_ENGINE
        return try {
            JSONObject(raw).optString("searchEngine", DEFAULT_ENGINE).ifEmpty { DEFAULT_ENGINE }
        } catch (_: Exception) {
            DEFAULT_ENGINE
        }
    }

    override fun getType(uri: Uri): String = "vnd.android.cursor.item/search-engine"

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    private data class EngineMeta(
        val label: String,
        val letter: String,
        val color: String,
        val queryTemplate: String,
        val homeUrl: String,
    )

    companion object {
        const val AUTHORITY = "ru.shubka.browser.settings"
        const val PATH_ENGINE = "engine"

        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val SETTINGS_KEY = "flutter.shubka.settings.v1"
        private const val DEFAULT_ENGINE = "yandex"

        private val COLUMNS = arrayOf(
            "engine",
            "label",
            "letter",
            "color",
            "query_template",
            "home_url",
        )

        private val ENGINES = mapOf(
            "yandex" to EngineMeta("Яндекс", "Я", "#FFCC0000", "https://yandex.ru/search/?text=%s", "https://ya.ru"),
            "google" to EngineMeta("Google", "G", "#FF4285F4", "https://www.google.com/search?q=%s", "https://www.google.com"),
            "bing" to EngineMeta("Bing", "b", "#FF0C8484", "https://www.bing.com/search?q=%s", "https://www.bing.com"),
            "mailru" to EngineMeta("Mail.ru", "@", "#FF005FF9", "https://go.mail.ru/search?q=%s", "https://go.mail.ru"),
        )
    }
}
