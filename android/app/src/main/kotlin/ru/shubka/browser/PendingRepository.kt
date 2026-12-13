package ru.shubka.browser

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Отложенные (pending) записи паролей, сохранённые пока основное хранилище
 * заблокировано мастер-паролем. Хранятся отдельным шифрованным блобом
 * (AES-GCM, ключ в Android Keystore) и при разблокировке хранилища
 * переносятся в основные записи.
 */
class PendingRepository(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("shubka_pending", Context.MODE_PRIVATE)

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
        val blob = prefs.getString("pending", null) ?: return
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
        prefs.edit().putString("pending", blob).apply()
    }

    @Synchronized
    fun list(): List<LoginRecord> {
        ensureLoaded()
        return ArrayList(cache)
    }

    @Synchronized
    fun upsert(record: LoginRecord) {
        ensureLoaded()
        val idx = cache.indexOfFirst {
            record.domain.isNotEmpty() &&
                it.domain.equals(record.domain, ignoreCase = true) &&
                it.username.equals(record.username, ignoreCase = true)
        }
        if (idx >= 0) cache[idx] = record else cache.add(record)
        persist()
    }

    @Synchronized
    fun clearAll() {
        ensureLoaded()
        cache.clear()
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
}
