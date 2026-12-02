package kz.fangapp.delivery.data.state

import android.content.Context
import android.content.Intent
import android.net.Uri
import kz.fangapp.delivery.BuildConfig

/**
 * Legal documents (Terms of Service, Privacy Policy, personal-data consent under RK Law No. 94-V).
 * The site is set with `legal.baseUrl` in local.properties; VERSION goes to the backend on sign-up
 * so it can prove which edition the user accepted — bump it whenever the texts change.
 */
object LegalDocs {
    const val VERSION = "2026-12-02"

    enum class Doc(val path: String, val titleKey: String) {
        TERMS("terms", "legal_terms"),
        PRIVACY("privacy", "legal_privacy"),
        CONSENT("consent", "legal_consent")
    }

    fun url(doc: Doc): String = BuildConfig.LEGAL_BASE_URL.trimEnd('/') + "/" + doc.path

    fun open(context: Context, doc: Doc) {
        runCatching {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url(doc))).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    /** Splits "I accept the {terms:Terms} and …" into plain text and linked pieces. */
    fun parse(template: String): List<Pair<String, Doc?>> {
        val out = mutableListOf<Pair<String, Doc?>>()
        var last = 0
        Regex("""\{(terms|privacy|consent):([^}]*)\}""").findAll(template).forEach { m ->
            if (m.range.first > last) out += template.substring(last, m.range.first) to null
            out += m.groupValues[2] to Doc.valueOf(m.groupValues[1].uppercase())
            last = m.range.last + 1
        }
        if (last < template.length) out += template.substring(last) to null
        return out
    }
}
