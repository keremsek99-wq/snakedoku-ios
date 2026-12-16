"""Builds the bundled level packs.

  python3 pipeline/build_packs.py            # writes Snakedoku/Resources/levels.json + daily.json
  python3 pipeline/build_packs.py --order    # re-sorts the existing levels.json only (no regeneration)

Endless ladder: 1,000 levels. Since 1.4 the bundled pack is built in two steps:
this script (the 1,000 original boards, version 1), then pipeline/ladder14.py, which
re-slots them into the 1.4 rhythm and adds boards with sewing-box pieces (version 2). Daily: one puzzle per calendar day, 2026-12-07 .. 2028-12-31.
Weekday sets difficulty (Mon/Tue easy, Wed-Fri medium, Sat/Sun hard).

Ladder order (since 1.2.1): every slot keeps the tier ladder_tier() gives it, so the
board sizes keep their rhythm, but each tier's puzzles are handed out from easiest
to hardest by solver effort ("nodes"). Before this, a few "easy" 6x6 boards needed
five times the search of their neighbours (level 34) and 8x8 walls of 15-30k nodes
sat at levels 71 and 77.
"""
from __future__ import annotations

import datetime as dt
import json
import sys
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from zipgen import generate  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Snakedoku" / "Resources"
LEVELS = 1000
DAILY_FROM = dt.date(2026, 12, 7)
DAILY_TO = dt.date(2028, 12, 31)
WEEKDAY_TIER = ["easy", "easy", "medium", "medium", "medium", "hard", "hard"]


def ladder_tier(level: int) -> str:
    """Level 1-based. Gentle start, then a repeating cycle that gets harder."""
    if level <= 12:
        return "intro"
    if level <= 60:
        return "easy" if level % 4 else "medium"
    if level <= 200:
        return ["easy", "medium", "medium", "easy", "medium", "hard"][level % 6]
    return ["medium", "hard", "medium", "hard", "easy", "hard"][level % 6]


def level_seed(level: int) -> int:
    return 0x5AA4E000 + level


def daily_seed(day: dt.date) -> int:
    return int(day.strftime("%Y%m%d")) * 7919 + 17


def encode(p, extra: dict) -> dict:
    return {
        **extra,
        "r": p.rows,
        "c": p.cols,
        "clues": [[cell, k] for cell, k in sorted(p.clues.items(), key=lambda kv: kv[1])],
        "walls": [list(w) for w in p.walls],
        "sol": p.solution,
        "nodes": p.nodes,
    }


INTRO_LEVELS = 12


def order_ladder(levels: list[dict]) -> list[dict]:
    """Keeps each slot's tier but fills a tier's slots from its easiest puzzle to its
    hardest. The intro levels stay as they are. Renumbers "n"."""
    head, rest = levels[:INTRO_LEVELS], levels[INTRO_LEVELS:]
    pools: dict[str, list[dict]] = {}
    for lv in rest:
        pools.setdefault(lv["tier"], []).append(lv)
    for pool in pools.values():
        pool.sort(key=lambda lv: lv["nodes"])
    picks = {tier: iter(pool) for tier, pool in pools.items()}
    ordered = [dict(lv) for lv in head] + [dict(next(picks[lv["tier"]])) for lv in rest]
    for number, lv in enumerate(ordered, start=1):
        lv["n"] = number
    return ordered


def make_level(level: int) -> dict:
    tier = ladder_tier(level)
    return encode(generate(level_seed(level), tier), {"n": level, "tier": tier})


def make_daily(ordinal: int) -> dict:
    day = dt.date.fromordinal(ordinal)
    tier = WEEKDAY_TIER[day.weekday()]
    return encode(generate(daily_seed(day), tier), {"date": day.isoformat(), "tier": tier})


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    if "--order" in sys.argv:
        path = OUT / "levels.json"
        pack = json.loads(path.read_text())
        pack["levels"] = order_ladder(pack["levels"])
        path.write_text(json.dumps(pack, separators=(",", ":")) + "\n")
        print(f"ordered {len(pack['levels'])} levels")
        return
    with Pool() as pool:
        levels = order_ladder(pool.map(make_level, range(1, LEVELS + 1), chunksize=8))
        days = pool.map(make_daily, range(DAILY_FROM.toordinal(), DAILY_TO.toordinal() + 1), chunksize=8)
    (OUT / "levels.json").write_text(json.dumps({"version": 1, "levels": levels}, separators=(",", ":")) + "\n")
    (OUT / "daily.json").write_text(json.dumps({"version": 1, "days": days}, separators=(",", ":")) + "\n")
    print(f"levels {len(levels)}, days {len(days)}")


if __name__ == "__main__":
    main()
