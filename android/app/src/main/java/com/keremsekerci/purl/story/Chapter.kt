package com.keremsekerci.purl.story

/** 24 levels make one chapter quilt. Chapters 1–10 tell Nine's story; after that the quilts are seasonal. */
data class Chapter(val number: Int) {
    val firstLevel: Int get() = (number - 1) * SIZE + 1
    val lastLevel: Int get() = number * SIZE
    val levels: IntRange get() = firstLevel..lastLevel

    /** English user-facing title. Seasonal titles are already formatted ("Winter quilt 1"). */
    fun title(format: (String, Int) -> String = { key, n -> key.replace("%lld", n.toString()) }): String {
        if (number <= STORY.size) return STORY[number - 1]
        val extra = number - STORY.size - 1
        val round = extra / 4 + 1
        val key = when (extra % 4) {
            0 -> "Winter quilt %lld"
            1 -> "Spring quilt %lld"
            2 -> "Summer quilt %lld"
            else -> "Autumn quilt %lld"
        }
        return format(key, round)
    }

    fun seasonalKey(): String? {
        if (number <= STORY.size) return null
        val extra = number - STORY.size - 1
        return when (extra % 4) {
            0 -> "Winter quilt %lld"
            1 -> "Spring quilt %lld"
            2 -> "Summer quilt %lld"
            else -> "Autumn quilt %lld"
        }
    }

    fun seasonalRound(): Int {
        val extra = number - STORY.size - 1
        return extra / 4 + 1
    }

    val palette: List<Long> get() = PALETTES[(number - 1) % PALETTES.size]

    companion object {
        const val SIZE = 24

        fun fromLevel(level: Int) = Chapter((maxOf(1, level) - 1) / SIZE + 1)

        fun slot(level: Int): Int = (maxOf(1, level) - 1) % SIZE

        fun isLastPatch(level: Int): Boolean = slot(level) == SIZE - 1

        val STORY = listOf(
            "Nine's kitchen",
            "Summer by the sea",
            "Grandpa's boat",
            "First snow",
            "Auntie's bakery",
            "The wedding",
            "Moving away",
            "Postcards from afar",
            "A new baby",
            "Coming home",
        )

        val PALETTES: List<List<Long>> = listOf(
            listOf(0xC8553D, 0xD9A441, 0x7E9F7A, 0x2F4B7C, 0xD98C8C, 0xB5835A),
            listOf(0x2F6F8F, 0x4E9CB8, 0xE2B04A, 0xE07A5F, 0x7FB3A6, 0x3D5A80),
            listOf(0x1F4E79, 0xC8553D, 0xE9C46A, 0x6B8F71, 0x8C6BA8, 0x4A90A4),
            listOf(0x5B7DB1, 0x8FA9C9, 0xC8553D, 0x2F4B7C, 0x9DB4A0, 0xB07BAC),
            listOf(0xD9A441, 0xB5835A, 0xC8553D, 0xE8C07D, 0x8C5A3C, 0x7E9F7A),
            listOf(0xD98C8C, 0xC46A7E, 0xE9C46A, 0x7E9F7A, 0x8C6BA8, 0xE89F8C),
            listOf(0x6E7F99, 0x8C6BA8, 0xB5835A, 0x5F7D5B, 0xC8553D, 0x3D5A80),
            listOf(0xE07A5F, 0x3D405B, 0x81B29A, 0xE2B04A, 0x2F6F8F, 0xC46A7E),
            listOf(0x7FA7C9, 0xE8A0A0, 0x9BC1BC, 0xD9A441, 0x8C6BA8, 0x81B29A),
            listOf(0xC8553D, 0x2F4B7C, 0xD9A441, 0x7E9F7A, 0x8C6BA8, 0x3E8A86),
        )
    }
}
