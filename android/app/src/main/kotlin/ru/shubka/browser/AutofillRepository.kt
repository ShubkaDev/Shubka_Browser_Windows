package ru.shubka.browser

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Репозиторий записей автозаполнения (зеркало хранилища паролей).
 *
 * Записи хранятся в SharedPreferences одной шифрованной строкой
 * (JSON-массив) — шифрование выполняет [{@link CryptoStore}] аппаратным
 * ключом Android Keystore. Так пароли не видны в открытом виде на диске.
 */
class AutofillRepository(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("shubka_autofill", Context.MODE_PRIVATE)

    private val cache = mutableListOf<LoginRecord>()
    private var initialized = false

    data class LoginRecord(
        val id: String,
        val domain: String,
        val username: String,
        val password: String,
        val title: String,
    )

    @Synchronized
    private fun ensureLoaded() {
        if (initialized) return
        initialized = true
        cache.clear()
        val blob = prefs.getString("logins", null) ?: run {
            return
        }
        try {
            val arr = JSONArray(CryptoStore.decrypt(blob))
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                cache.add(
                    LoginRecord(
                        id = o.optString("id"),
                        domain = o.optString("domain"),
                        username = o.optString("username"),
                        password = o.optString("password"),
                        title = o.optString("title"),
                    ),
                )
            }
        } catch (e: Exception) {
            // повреждено или сменилось устройство — начинаем с чистого списка
            cache.clear()
        }
    }

    @Synchronized
    private fun persist() {
        val arr = JSONArray()
        for (r in cache) {
            arr.put(
                JSONObject()
                    .put("id", r.id)
                    .put("domain", r.domain)
                    .put("username", r.username)
                    .put("password", r.password)
                    .put("title", r.title),
            )
        }
        val blob = try {
            CryptoStore.encrypt(arr.toString())
        } catch (e: Exception) {
            return
        }
        prefs.edit().putString("logins", blob).apply()
    }

    @Synchronized
    fun list(): List<LoginRecord> {
        ensureLoaded()
        return ArrayList(cache)
    }

    /** Возвращает записи, домен которых совпадает (или похож) на запрошенный. */
    @Synchronized
    fun findByDomain(domain: String): List<LoginRecord> {
        ensureLoaded()
        val d = normalize(domain)
        return cache.filter { d.isNotEmpty() && normalize(it.domain).endsWith(d) }
    }

    @Synchronized
    fun upsert(record: LoginRecord) {
        ensureLoaded()
        val idx = cache.indexOfFirst { it.id == record.id && record.id.isNotEmpty() }
        if (idx >= 0) cache[idx] = record else cache.add(record)
        persist()
    }

    @Synchronized
    fun delete(id: String): Boolean {
        ensureLoaded()
        val before = cache.size
        cache.removeAll { it.id == id }
        val removed = cache.size < before
        if (removed) persist()
        return removed
    }

    @Synchronized
    fun clearAll() {
        ensureLoaded()
        cache.clear()
        persist()
    }

    private fun normalize(domain: String): String {
        var d = domain.trim().lowercase()
        // убираем схему и параметры
        val scheme = d.indexOf("://")
        if (scheme >= 0) d = d.substring(scheme + 3)
        val slash = d.indexOf('/')
        if (slash >= 0) d = d.substring(0, slash)
        val q = d.indexOf('?')
        if (q >= 0) d = d.substring(0, q)
        if (d.startsWith("www.")) d = d.substring(4)
        return d
    }
}