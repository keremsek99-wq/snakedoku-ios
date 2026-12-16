"""1.4 ladder: rhythm and sewing-box pieces on top of the 1,000 existing puzzles.

  python3 pipeline/ladder14.py       # rewrites Snakedoku/Resources/levels.json (version 2)

- Levels 1-48 stay exactly as they are.
- From 49 on, every existing puzzle stays in the pack (none is dropped), re-slotted:
    every 10th level  "hard"      the next existing hard board (+1 needle, gold stitch)
    every 30th level  "veryhard"  a new 8x8 board with few buttons (+2 needles, gold stitch)
    after either      2 "breather" levels from the existing easy boards
- Chapters 3-6 each bring one sewing-box piece (thimble, ribbon, two-hole button,
  needle-hole tunnel). The chapter's first 3 ordinary slots teach it on a small board,
  then every third ordinary slot uses it. From chapter 7, every third ordinary slot
  uses one learned piece or a mix.
- Existing boards keep their difficulty order (easiest first within each tier).
  The pack ends when every existing puzzle has a slot (about 1,290 levels).
Records carry "kind" (regular, hard, veryhard, breather, teach, piece) and, for new
boards, "piece" and "seed" so CI can regenerate them.
"""
from __future__ import annotations

import json
import sys
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from mechanics import PIECES, encode, generate_mech  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "Snakedoku" / "Resources" / "levels.json"
KEEP = 48
CHAPTER = 24
PIECE_CHAPTER = {3: "thimble", 4: "ribbon", 5: "button", 6: "tunnel"}
LATE_CYCLE = ["thimble", "ribbon", "button", "tunnel", "mixed"]


def chapter_of(level: int) -> int:
    return (level - 1) // CHAPTER + 1


def learned_at(level: int) -> tuple[str, ...]:
    c = chapter_of(level)
    return tuple(p for ch, p in sorted(PIECE_CHAPTER.items()) if ch <= c)


def seed_for(level: int) -> int:
    return 0x14A00000 + level


def special(level: int) -> str | None:
    if level % 30 == 0:
        return "veryhard"
    if level % 10 == 0:
        return "hard"
    if level % 10 in (1, 2) and level > 10:
        return "breather"
    return None


def plan(existing: list[dict]) -> list[dict]:
    """Slots from level 49 until every existing puzzle is placed. New boards are
    placeholders ({"new": tier, ...}) filled in by `fill`."""
    pools: dict[str, list[dict]] = {"easy": [], "medium": [], "hard": []}
    for lv in existing:
        pools[lv["tier"] if lv["tier"] in pools else "easy"].append(lv)
    for pool in pools.values():
        pool.sort(key=lambda lv: lv["nodes"])

    def take(*order: str) -> dict | None:
        for tier in order:
            if pools[tier]:
                return pools[tier].pop(0)
        return None

    slots: list[dict] = []
    level = KEEP
    taught: dict[int, int] = {}
    ordinary_count: dict[int, int] = {}
    regular_flip = 0
    late_turn = 0
    while any(pools.values()):
        level += 1
        c = chapter_of(level)
        kind = special(level)
        if kind == "veryhard":
            slots.append({"new": "veryhard", "kind": "veryhard", "n": level})
            continue
        if kind == "hard":
            lv = take("hard", "medium", "easy")
            slots.append({**lv, "kind": "hard", "n": level})
            continue
        if kind == "breather":
            lv = take("easy", "medium", "hard")
            slots.append({**lv, "kind": "breather", "n": level})
            continue
        piece = PIECE_CHAPTER.get(c)
        if piece and taught.get(c, 0) < 3:
            taught[c] = taught.get(c, 0) + 1
            slots.append({"new": f"teach_{piece}", "kind": "teach", "piece": piece, "n": level})
            continue
        ordinary_count[c] = ordinary_count.get(c, 0) + 1
        if c >= 3 and ordinary_count[c] % 3 == 0:
            if piece:
                tier = piece
            else:
                tier = LATE_CYCLE[late_turn % len(LATE_CYCLE)]
                late_turn += 1
            slots.append({"new": tier, "kind": "piece", "piece": tier, "n": level})
            continue
        regular_flip += 1
        lv = take("medium", "hard", "easy") if regular_flip % 2 else take("hard", "medium", "easy")
        slots.append({**lv, "kind": "regular", "n": level})
    return slots


def make(slot: dict) -> dict:
    if "new" not in slot:
        return slot
    level = slot["n"]
    seed = seed_for(level)
    p = generate_mech(seed, slot["new"], learned_at(level))
    extra = {"n": level, "tier": slot["new"], "kind": slot["kind"], "seed": seed}
    if "piece" in slot:
        extra["piece"] = slot["piece"]
    return encode(p, extra)


def main() -> None:
    pack = json.loads(PACK.read_text())
    if pack.get("version") != 1:
        sys.exit("levels.json is not the 1,000-level version 1 pack")
    levels = pack["levels"]
    head = [{**lv, "kind": "regular"} for lv in levels[:KEEP]]
    slots = plan(levels[KEEP:])
    with Pool() as pool:
        rest = pool.map(make, slots, chunksize=4)
    out = head + rest
    for number, lv in enumerate(out, start=1):
        assert lv["n"] == number, (number, lv["n"])
    PACK.write_text(json.dumps({"version": 2, "levels": out}, separators=(",", ":")) + "\n")
    kinds: dict[str, int] = {}
    for lv in out:
        kinds[lv["kind"]] = kinds.get(lv["kind"], 0) + 1
    print(f"levels {len(out)}: {kinds}")


if __name__ == "__main__":
    main()
