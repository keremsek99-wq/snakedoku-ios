package com.keremsekerci.purl.services

/**
 * Play Billing product ids. They follow the Android application id
 * (`com.keremsekerci.purl`) rather than the iOS bundle
 * (`com.keremsekerci.snakedoku.noads`, `.needles10`, `.needles30`, `.needles80`).
 * Play Console products are created per Android app, so the prefix matches the
 * package the owner will register. The product kinds match iOS: one
 * non-consumable and three consumable needle packs.
 */
enum class NeedlePack(val productId: String, val needles: Int) {
    small("com.keremsekerci.purl.needles10", 10),
    medium("com.keremsekerci.purl.needles30", 30),
    large("com.keremsekerci.purl.needles80", 80),
    ;

    val signal: String get() = needles.toString()

    companion object {
        fun fromId(id: String): NeedlePack? = entries.firstOrNull { it.productId == id }
    }
}

object Products {
    const val NO_ADS = "com.keremsekerci.purl.noads"
    val allIds: List<String> = listOf(NO_ADS) + NeedlePack.entries.map { it.productId }
}
