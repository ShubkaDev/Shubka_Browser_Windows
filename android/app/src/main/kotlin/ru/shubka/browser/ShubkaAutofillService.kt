package ru.shubka.browser

import android.app.assist.AssistStructure
import android.os.CancellationSignal
import android.service.autofill.AutofillService
import android.service.autofill.Dataset
import android.service.autofill.FillCallback
import android.service.autofill.FillContext
import android.service.autofill.FillRequest
import android.service.autofill.FillResponse
import android.service.autofill.SaveCallback
import android.service.autofill.SaveInfo
import android.service.autofill.SaveRequest
import android.util.Log
import android.view.ViewStructure
import android.view.autofill.AutofillId
import android.view.autofill.AutofillValue
import android.widget.RemoteViews

/**
 * Системный AutofillService Shubka Browser.
 *
 * Может быть назначен провайдером автозаполнения по умолчанию в настройках
 * Android. При заполнении форм предлагает логины из защищённого зеркала
 * ([AutofillRepository]), определяя поля логина и пароля по autofill-подсказкам
 * структуры формы, а домен — по [AssistStructure.ViewNode.getWebDomain].
 */
class ShubkaAutofillService : AutofillService() {

    private val repo by lazy { AutofillRepository(applicationContext) }

    private val passwordHints = listOf(
        "password", "passwd", "pwd", "currentpassword", "newpassword",
        "confirmpassword", "senha",
    )
    private val usernameHints = listOf(
        "username", "user", "login", "email", "e-mail", "userid",
        "account", "phone", "tel", "mail",
    )

    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback,
    ) {
        try {
            callback.onSuccess(buildFillResponse(request))
        } catch (e: Exception) {
            Log.w("ShubkaAutofill", "onFillRequest error", e)
            callback.onSuccess(null)
        }
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        // Записи сохраняются через собственное приложение (Vault) и
        // синхронизируются в зеркало через мост. Здесь просто подтверждаем.
        callback.onSuccess()
    }

    private fun buildFillResponse(request: FillRequest): FillResponse? {
        val ctx = request.fillContexts.lastOrNull() ?: return null
        val structure = ctx.structure ?: return null

        val passwordIds = mutableListOf<AutofillId>()
        val usernameIds = mutableListOf<AutofillId>()
        val domainHolder = Array<String?>(1) { null }

        for (w in 0 until structure.windowNodeCount) {
            val root = try {
                structure.getWindowNodeAt(w).rootViewNode
            } catch (e: Exception) {
                null
            } ?: continue
            walkStructure(root, passwordIds, usernameIds, domainHolder)
        }

        if (passwordIds.isEmpty()) return null

        var domain = domainHolder[0].orEmpty()
        if (domain.isBlank()) domain = request.getClientPackageOrEmpty()
        if (domain.isBlank()) return null

        val candidates = repo.findByDomain(domain)
        if (candidates.isEmpty()) return null

        val response = FillResponse.Builder()
        candidates.forEachIndexed { index, candidate ->
            val views = RemoteViews(packageName, android.R.layout.simple_list_item_1)
            val label = if (candidate.title.isNotBlank()) candidate.title else candidate.username
            views.setTextViewText(android.R.id.text1, "$label — Shubka")

            val dataset = Dataset.Builder(views)
            if (usernameIds.isNotEmpty()) {
                dataset.setValue(usernameIds[0], AutofillValue.forText(candidate.username))
            }
            dataset.setValue(passwordIds[0], AutofillValue.forText(candidate.password))
            response.addDataset(dataset.build())

            if (index == 0) {
                val ids = buildList {
                    if (usernameIds.isNotEmpty()) add(usernameIds[0])
                    add(passwordIds[0])
                }.toTypedArray()
                response.setSaveInfo(
                    SaveInfo.Builder(SaveInfo.SAVE_DATA_TYPE_PASSWORD, ids).build(),
                )
            }
        }
        return response.build()
    }

    private fun walkStructure(
        node: AssistStructure.ViewNode,
        passwordIds: MutableList<AutofillId>,
        usernameIds: MutableList<AutofillId>,
        domain: Array<String?>,
    ) {
        if (domain[0] == null) {
            node.webDomain?.takeIf { it.isNotBlank() }?.let { domain[0] = it }
        }
        val id = node.autofillId
        val hints = node.autofillHints.orEmpty()
        if (id != null) {
            if (hints.any { hint -> passwordHints.any { hint.contains(it) } }) {
                passwordIds.add(id)
            } else if (hints.any { hint -> usernameHints.any { hint.contains(it) } }) {
                usernameIds.add(id)
            }
        }
        for (i in 0 until node.childCount) {
            val child = try {
                node.getChildAt(i)
            } catch (e: Exception) {
                null
            } ?: continue
            walkStructure(child, passwordIds, usernameIds, domain)
        }
    }

    private fun FillRequest.getClientPackageOrEmpty(): String {
        return getClientState()?.getString("client_package") ?: ""
    }
}