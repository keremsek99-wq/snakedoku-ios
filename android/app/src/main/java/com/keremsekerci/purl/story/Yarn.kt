package com.keremsekerci.purl.story

/** Purl's yarn colours. Terracotta from the start; finishing chapter N earns one more. */
data class Yarn(
    val id: String,
    val name: String,
    val mainHex: Long,
    val darkHex: Long,
    val lightHex: Long,
    /** 0 = owned from the start; N = earned by finishing chapter N. */
    val chapter: Int,
) {
    fun isOwned(nextLevel: Int): Boolean = chapter == 0 || nextLevel > Chapter(chapter).lastLevel

    companion object {
        val terracotta = Yarn("terracotta", "Terracotta", 0xC8553D, 0x9C3E2B, 0xE58A6E, 0)

        val all = listOf(
            terracotta,
            Yarn("sage", "Kitchen sage", 0x7E9F7A, 0x5F7D5B, 0xA9C3A5, 1),
            Yarn("seaglass", "Sea glass", 0x4E9CB8, 0x2F6F8F, 0x8CC3D6, 2),
            Yarn("harbour", "Harbour teal", 0x3E8A86, 0x2B6662, 0x7CB8B4, 3),
            Yarn("frost", "Frost", 0x8FA9C9, 0x5B7DB1, 0xC7D6E8, 4),
            Yarn("cinnamon", "Cinnamon", 0xB5835A, 0x8C5A3C, 0xD4AA82, 5),
            Yarn("rose", "Wedding rose", 0xC46A7E, 0x9A4B5E, 0xE39AAB, 6),
            Yarn("plum", "Plum", 0x8C6BA8, 0x664C80, 0xB59ACB, 7),
            Yarn("olive", "Olive", 0x8A8F3C, 0x666A2A, 0xB4B86E, 8),
            Yarn("lullaby", "Lullaby", 0xE8A0A0, 0xC07474, 0xF4C7C7, 9),
            Yarn("midnight", "Midnight", 0x3D405B, 0x2A2C40, 0x6E7194, 10),
        )

        fun find(id: String): Yarn = all.firstOrNull { it.id == id } ?: terracotta

        fun earned(byChapter: Int): Yarn? = all.firstOrNull { it.chapter == byChapter && byChapter > 0 }
    }
}
