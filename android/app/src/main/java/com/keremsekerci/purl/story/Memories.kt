package com.keremsekerci.purl.story

/** Wordless memories. Chapters 1–10 have three frames. Captions match the iOS catalog keys. */
object Memories {
    const val framesPerChapter = 3

    fun has(chapter: Chapter): Boolean = chapter.number in 1..10

    val captions: Map<Int, List<String>> = mapOf(
        1 to listOf(
            "The double teapot steams on Nine's stove.",
            "Ada has tea and simit at the kitchen table.",
            "Nine and Ada laugh while Düğüm naps under the table.",
        ),
        2 to listOf(
            "A striped umbrella on a summer beach.",
            "Ada builds a sandcastle while Grandpa rests in the shade.",
            "Ice cream at sunset, gulls over the water.",
        ),
        3 to listOf(
            "Grandpa's little boat waits by the hills.",
            "Grandpa and Ada fish together; a fish leaps.",
            "The boat comes home under the moon with a lantern and a basket of fish.",
        ),
        4 to listOf(
            "The first snow falls past Nine's window; Düğüm watches.",
            "Ada and Grandpa build a snowman in the garden.",
            "Nine has knitted Ada a scarf; Düğüm gets one too.",
        ),
        5 to listOf(
            "Morning at Auntie's bakery; the first loaves are in the window.",
            "Auntie takes fresh bread out of the oven while Ada watches.",
            "Ada and Auntie bake cookies shaped like buttons.",
        ),
        6 to listOf(
            "Lights and bunting go up in the garden for the wedding.",
            "Auntie marries under a rose arch; Ada scatters petals.",
            "Nine and Grandpa dance under the lights; Düğüm wears a bow tie.",
        ),
        7 to listOf(
            "Boxes fill Auntie's house; Ada hides in one.",
            "Grandpa carries Auntie's boxes out to the van.",
            "Nine and Ada wave as the van drives away.",
        ),
        8 to listOf(
            "A postcard from Auntie arrives in the letterbox.",
            "Nine pins each postcard to the kitchen wall.",
            "Ada draws a postcard back for Auntie.",
        ),
        9 to listOf(
            "A photo arrives: Auntie has a new baby.",
            "Nine knits a tiny blanket for the baby.",
            "Ada and Nine send the blanket off in a parcel.",
        ),
        10 to listOf(
            "Nine, Grandpa and Ada wait at the station.",
            "Auntie is home with the baby; Ada runs to meet them.",
            "Everyone is home, under Nine's finished quilt.",
        ),
    )
}

object Prologue {
    val captions = listOf(
        "A stormy night in Nine's sitting room. Her quilt rests on the armchair.",
        "The window bursts open, Düğüm the kitten leaps in and the quilt's patches scatter.",
        "In the yarn basket, a ball of yarn wakes up as Purl, with Nine's needle on its head.",
        "Nine smiles at the empty quilt frame. Purl is ready to stitch it back together.",
    )
}
