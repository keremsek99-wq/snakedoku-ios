"""Validates the bundled packs. Fast checks on every puzzle; full uniqueness proof on a sample.

  python3 pipeline/check_packs.py           # sample every 25th puzzle for uniqueness
  python3 pipeline/check_packs.py --all     # prove uniqueness for every puzzle (slow)
"""
from __future__ import annotations

import datetime as dt
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from zipgen import edge, solve  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Snakedoku" / "Resources"


def check(p: dict, label: str, prove: bool) -> list[str]:
    errs = []
    r, c = p["r"], p["c"]
    n = r * c
    sol = p["sol"]
    clues = {cell: k for cell, k in p["clues"]}
    walls = {edge(a, b) for a, b in p["walls"]}
    if sorted(sol) != list(range(n)):
        errs.append(f"{label}: solution does not cover every cell once")
    for a, b in zip(sol, sol[1:]):
        ra, ca = divmod(a, c)
        rb, cb = divmod(b, c)
        if abs(ra - rb) + abs(ca - cb) != 1:
            errs.append(f"{label}: non-adjacent step {a}->{b}")
        if edge(a, b) in walls:
            errs.append(f"{label}: solution crosses wall {a}-{b}")
    seen = [clues[x] for x in sol if x in clues]
    if seen != list(range(1, len(clues) + 1)):
        errs.append(f"{label}: numbers not 1..K along the solution")
    if sol and (clues.get(sol[0]) != 1 or clues.get(sol[-1]) != len(clues)):
        errs.append(f"{label}: solution must start on 1 and end on the last number")
    for a, b in walls:
        ra, ca = divmod(a, c)
        rb, cb = divmod(b, c)
        if abs(ra - rb) + abs(ca - cb) != 1:
            errs.append(f"{label}: wall between non-adjacent cells {a}-{b}")
    if prove and not errs:
        sols, _ = solve(r, c, clues, walls, 2)
        if len(sols) != 1:
            errs.append(f"{label}: {len(sols)} solutions")
    return errs


def main() -> None:
    prove_all = "--all" in sys.argv
    levels = json.loads((RES / "levels.json").read_text())["levels"]
    days = json.loads((RES / "daily.json").read_text())["days"]
    errs: list[str] = []
    for i, p in enumerate(levels):
        if p["n"] != i + 1:
            errs.append(f"level index {i} has n={p['n']}")
        errs += check(p, f"L{p['n']}", prove_all or i % 25 == 0)
    prev = None
    for i, p in enumerate(days):
        day = dt.date.fromisoformat(p["date"])
        if prev and (day - prev).days != 1:
            errs.append(f"daily gap before {p['date']}")
        prev = day
        errs += check(p, f"D{p['date']}", prove_all or i % 25 == 0)
    if errs:
        print("\n".join(errs[:50]))
        sys.exit(f"{len(errs)} problems")
    print(f"ok: {len(levels)} levels, {len(days)} days ({days[0]['date']} .. {days[-1]['date']})")


if __name__ == "__main__":
    main()
