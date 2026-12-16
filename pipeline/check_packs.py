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
from mechanics import MechPuzzle, valid_solution  # noqa: E402
from mechanics import solve as solve_mech  # noqa: E402

PIECE_KEYS = ("thimbles", "ribbons", "tunnels", "straights")


def check_mech(p: dict, label: str, prove: bool) -> list[str]:
    """1.4 boards with sewing-box pieces."""
    clues = {cell: k for cell, k in p["clues"]}
    mp = MechPuzzle(p["r"], p["c"], clues, [tuple(w) for w in p["walls"]], p.get("thimbles", []),
                    {cell: d for cell, d in p.get("ribbons", [])}, [tuple(t) for t in p.get("tunnels", [])],
                    p.get("straights", []), p["sol"], p["nodes"])
    errs = [f"{label}: {e}" for e in valid_solution(mp)]
    pieces = set(mp.arrows) | set(mp.straights) | {c for t in mp.tunnels for c in t} | set(mp.blocked)
    if pieces & set(clues):
        errs.append(f"{label}: a number sits on a piece")
    if prove and not errs:
        sols, nodes = solve_mech(mp.rows, mp.cols, clues, mp.walls, mp.blocked, mp.arrows, mp.tunnels, mp.straights, 2)
        if nodes is None or len(sols) != 1:
            errs.append(f"{label}: {'undecided' if nodes is None else len(sols)} solutions")
    return errs

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Snakedoku" / "Resources"


def check(p: dict, label: str, prove: bool) -> list[str]:
    if any(key in p for key in PIECE_KEYS):
        # Boards with pieces are new in 1.4: every one is proven, not a sample.
        return check_mech(p, label, True)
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
    pack = json.loads((RES / "levels.json").read_text())
    levels = pack["levels"]
    if pack.get("version", 1) >= 2:
        # 1.4 rhythm: every 10th level hard, every 30th very hard, then two breathers.
        for p in levels[48:]:
            n, kind = p["n"], p.get("kind")
            want = "veryhard" if n % 30 == 0 else "hard" if n % 10 == 0 else "breather" if n % 10 in (1, 2) else None
            if want and kind != want:
                errs_rhythm = f"L{n}: kind {kind}, expected {want}"
                sys.exit(errs_rhythm)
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
