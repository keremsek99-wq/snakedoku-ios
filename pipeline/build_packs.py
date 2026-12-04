"""Builds the bundled level packs.

  python3 pipeline/build_packs.py            # writes Snakedoku/Resources/levels.json + daily.json

Endless ladder: 1,000 levels. Daily: one puzzle per calendar day, 2026-12-07 .. 2028-12-31.
Weekday sets difficulty (Mon/Tue easy, Wed-Fri medium, Sat/Sun hard).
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


def make_level(level: int) -> dict:
    tier = ladder_tier(level)
    return encode(generate(level_seed(level), tier), {"n": level, "tier": tier})


def make_daily(ordinal: int) -> dict:
    day = dt.date.fromordinal(ordinal)
    tier = WEEKDAY_TIER[day.weekday()]
    return encode(generate(daily_seed(day), tier), {"date": day.isoformat(), "tier": tier})


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with Pool() as pool:
        levels = pool.map(make_level, range(1, LEVELS + 1), chunksize=8)
        days = pool.map(make_daily, range(DAILY_FROM.toordinal(), DAILY_TO.toordinal() + 1), chunksize=8)
    (OUT / "levels.json").write_text(json.dumps({"version": 1, "levels": levels}, separators=(",", ":")) + "\n")
    (OUT / "daily.json").write_text(json.dumps({"version": 1, "days": days}, separators=(",", ":")) + "\n")
    print(f"levels {len(levels)}, days {len(days)}")


if __name__ == "__main__":
    main()
