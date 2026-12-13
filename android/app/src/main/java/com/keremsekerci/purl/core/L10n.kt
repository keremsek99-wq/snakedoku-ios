package com.keremsekerci.purl.core

import android.content.Context
import java.util.Locale

/** Looks up catalog keys (the English source strings) in the Android resources. */
object L10n {
    fun get(context: Context, key: String): String {
        val id = L10nIndex.ids[key] ?: return key
        return context.getString(id)
    }

    fun format(context: Context, key: String, vararg args: Any): String {
        val id = L10nIndex.ids[key] ?: return fallback(key, args)
        return try {
            context.getString(id, *args)
        } catch (_: Exception) {
            fallback(key, args)
        }
    }

    private fun fallback(key: String, args: Array<out Any>): String {
        var text = key
        for (arg in args) {
            text = text.replaceFirst("%lld", arg.toString())
                .replaceFirst("%@", arg.toString())
                .replaceFirst("%d", arg.toString())
                .replaceFirst("%s", arg.toString())
        }
        return text
    }
}

fun Context.t(key: String): String = L10n.get(this, key)

fun Context.tf(key: String, vararg args: Any): String = L10n.format(this, key, *args)

fun Context.kicker(key: String): String = t(key).kicker(resources.configuration.locales[0] ?: Locale.getDefault())
