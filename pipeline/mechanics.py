"""1.4 mechanics for Purl's path puzzles (prototype).

Same rule as zipgen.py (one line, buttons in order, every open hole once), plus the
sewing-box pieces:

  thimble  (yüksük)      a closed hole: the line never enters it, it does not count
  ribbon   (kurdele)     a one-way hole: the line leaves it in the ribbon's direction
  tunnel   (iğne deliği) two needle holes: entering one, the line comes out of the other
                         (the pair is one step of the line, wherever the holes are)

zipgen.py is left untouched, so the 1,000 existing levels regenerate bit for bit.
Every puzzle made here is proven to have exactly one solution.
"""
from __future__ import annotations

from dataclasses import dataclass, field

from zipgen import SplitMix64, edge, neighbours, renumber

DIRS = {"up": (-1, 0), "right": (0, 1), "down": (1, 0), "left": (0, -1)}


@dataclass
class MechPuzzle:
    rows: int
    cols: int
    clues: dict[int, int]
    walls: list[tuple[int, int]]
    blocked: list[int]                 # thimbles
    arrows: dict[int, str]             # ribbon cell -> direction it leaves in
    tunnels: list[tuple[int, int]]     # needle-hole pairs
    solution: list[int]
    nodes: int = 0
    meta: dict = field(default_factory=dict)


def step(cols: int, cell: int, direction: str) -> int:
    dr, dc = DIRS[direction]
    return cell + dr * cols + dc


def direction_of(cols: int, a: int, b: int) -> str | None:
    ra, ca = divmod(a, cols)
    rb, cb = divmod(b, cols)
    for name, (dr, dc) in DIRS.items():
        if ra + dr == rb and ca + dc == cb:
            return name
    return None


def graph(rows: int, cols: int, walls, blocked, tunnels):
    blocked = set(blocked)
    walls = set(walls)
    adj = []
    for u in range(rows * cols):
        if u in blocked:
            adj.append([])
            continue
        adj.append([v for v in neighbours(rows, cols, u) if v not in blocked and edge(u, v) not in walls])
    partner = {}
    for a, b in tunnels:
        partner[a] = b
        partner[b] = a
        if b not in adj[a]:
            adj[a].append(b)
        if a not in adj[b]:
            adj[b].append(a)
    return adj, partner


def solve(rows, cols, clues, walls=(), blocked=(), arrows=None, tunnels=(), limit=2, node_cap=2_000_000):
    """Return (solutions, nodes). Stops after `limit` solutions or `node_cap` nodes
    (then the second value is None: undecided)."""
    arrows = arrows or {}
    blocked = set(blocked)
    n = rows * cols
    active = n - len(blocked)
    adj, partner = graph(rows, cols, walls, blocked, tunnels)
    number = [0] * n
    for cell, k in clues.items():
        number[cell] = k
    last = max(clues.values())
    start = next(c for c, k in clues.items() if k == 1)
    end = next(c for c, k in clues.items() if k == last)
    visited = [False] * n
    for b in blocked:
        visited[b] = True
    path = [start]
    visited[start] = True
    sols: list[list[int]] = []
    nodes = 0
    capped = False

    def dead(head: int) -> bool:
        remaining = active - len(path)
        if remaining == 0:
            return False
        for w in range(n):
            if visited[w]:
                continue
            deg = 0
            for x in adj[w]:
                if not visited[x] or x == head:
                    deg += 1
            if deg == 0 or (deg == 1 and w != end):
                return True
        seen = [False] * n
        stack = [head]
        seen[head] = True
        count = 0
        while stack:
            u = stack.pop()
            for x in adj[u]:
                if not visited[x] and not seen[x]:
                    seen[x] = True
                    count += 1
                    stack.append(x)
        return count != remaining

    def moves(head: int, prev: int | None) -> list[int]:
        if head in arrows:
            target = step(cols, head, arrows[head])
            return [target] if 0 <= target < n and target in adj[head] else []
        if head in partner and prev != partner[head]:
            return [partner[head]]
        # A tunnel is only ever crossed hole to hole, never stepped onto as a neighbour
        # from its partner's side without going through.
        return [v for v in adj[head] if not (head in partner and v == partner[head])]

    def dfs(head: int, prev: int | None, want: int) -> None:
        nonlocal nodes, capped
        nodes += 1
        if nodes > node_cap:
            capped = True
            return
        if len(path) == active:
            if head == end:
                sols.append(path.copy())
            return
        for v in moves(head, prev):
            if visited[v]:
                continue
            k = number[v]
            if k and k != want:
                continue
            if v == end and len(path) + 1 != active:
                continue
            visited[v] = True
            path.append(v)
            if not dead(v):
                dfs(v, head, want + 1 if k else want)
            path.pop()
            visited[v] = False
            if len(sols) >= limit or capped:
                return

    dfs(start, None, 2)
    return sols, (None if capped else nodes)


def valid_solution(p: MechPuzzle) -> list[str]:
    """Rules check of the stored solution (no search)."""
    errs = []
    n = p.rows * p.cols
    blocked = set(p.blocked)
    want = sorted(set(range(n)) - blocked)
    if sorted(p.solution) != want:
        errs.append("solution does not cover every open hole once")
    partner = {}
    for a, b in p.tunnels:
        partner[a], partner[b] = b, a
    walls = set(p.walls)
    for i, (a, b) in enumerate(zip(p.solution, p.solution[1:])):
        tunnel_step = partner.get(a) == b
        if not tunnel_step:
            if direction_of(p.cols, a, b) is None:
                errs.append(f"non-adjacent step {a}->{b}")
            if edge(a, b) in walls:
                errs.append(f"crosses wall {a}-{b}")
        if a in p.arrows and step(p.cols, a, p.arrows[a]) != b:
            errs.append(f"ribbon at {a} not followed")
    for a, b in p.tunnels:
        ia, ib = p.solution.index(a), p.solution.index(b)
        if abs(ia - ib) != 1:
            errs.append(f"tunnel {a}-{b} not crossed")
    seen = [p.clues[x] for x in p.solution if x in p.clues]
    if seen != list(range(1, len(p.clues) + 1)):
        errs.append("numbers not 1..K along the solution")
    return errs


# --- Making a solution line ----------------------------------------------------

def random_line(rows, cols, blocked, tunnels, rng: SplitMix64, tries=12, cap=60_000):
    """A random line through every open hole that crosses each tunnel. Randomised
    depth-first search with the solver's dead-end pruning; restarts on a budget."""
    blocked = set(blocked)
    n = rows * cols
    active = n - len(blocked)
    adj, partner = graph(rows, cols, (), blocked, tunnels)
    open_cells = [c for c in range(n) if c not in blocked]
    for _ in range(tries):
        start = open_cells[rng.below(len(open_cells))]
        if start in partner:
            continue
        visited = [False] * n
        for b in blocked:
            visited[b] = True
        path = [start]
        visited[start] = True
        budget = [cap]

        def dead(head):
            remaining = active - len(path)
            if remaining == 0:
                return False
            ends = 0
            for w in open_cells:
                if visited[w]:
                    continue
                deg = sum(1 for x in adj[w] if not visited[x] or x == head)
                if deg == 0:
                    return True
                if deg == 1:
                    ends += 1
                    if ends > 1:
                        return True
            seen = {head}
            stack = [head]
            count = 0
            while stack:
                u = stack.pop()
                for x in adj[u]:
                    if not visited[x] and x not in seen:
                        seen.add(x)
                        count += 1
                        stack.append(x)
            return count != remaining

        def dfs(head, prev):
            budget[0] -= 1
            if budget[0] < 0:
                return False
            if len(path) == active:
                return True
            if head in partner and prev != partner[head]:
                options = [partner[head]]
            else:
                options = [v for v in adj[head] if not (head in partner and v == partner[head])]
                # Warnsdorff with noise: fewer free neighbours first.
                keyed = []
                for v in options:
                    free = sum(1 for x in adj[v] if not visited[x])
                    keyed.append((free * 8 + rng.below(8), v))
                options = [v for _, v in sorted(keyed)]
            for v in options:
                if visited[v]:
                    continue
                visited[v] = True
                path.append(v)
                if not dead(v) and dfs(v, head):
                    return True
                path.pop()
                visited[v] = False
                if budget[0] < 0:
                    return False
            return False

        if dfs(start, None):
            ok = all(abs(path.index(a) - path.index(b)) == 1 for a, b in tunnels)
            if ok and path[-1] not in partner:
                return path
    return None


def scatter(rows, cols, count, rng, avoid=frozenset(), min_gap=2):
    """`count` cells spread over the board (no two within `min_gap` steps)."""
    cells = []
    n = rows * cols
    for _ in range(400):
        if len(cells) == count:
            break
        c = rng.below(n)
        if c in avoid or c in cells:
            continue
        r, k = divmod(c, cols)
        if any(abs(r - r2) + abs(k - k2) < min_gap for r2, k2 in (divmod(x, cols) for x in cells)):
            continue
        cells.append(c)
    return cells


# --- Puzzles -------------------------------------------------------------------

# name: (rows, cols, start clues, min clues, max walls, wall %, thimbles, tunnels, ribbons)
MECH_TIERS = {
    # First three levels of a new piece: small, the piece is the point.
    "teach_thimble": (5, 5, 7, 5, 0, 0, 2, 0, 0),
    "teach_ribbon": (5, 5, 7, 4, 0, 0, 0, 0, 3),
    "teach_tunnel": (5, 5, 7, 5, 0, 0, 0, 1, 0),
    # Mixed into a chapter's regular levels.
    "thimble": (7, 7, 11, 7, 2, 30, 3, 0, 0),
    "ribbon": (7, 7, 11, 6, 1, 30, 0, 0, 4),
    "tunnel": (7, 7, 11, 7, 2, 30, 0, 1, 0),
    # The every-30th "very hard" patch: big, few buttons, a little of everything learned.
    "veryhard": (8, 8, 10, 5, 6, 60, 2, 1, 2),
}


def parity_ok(rows: int, cols: int, blocked, tunnels) -> bool:
    """A line on a chequerboard alternates colours, so without a tunnel (which may join
    two holes of one colour) the open holes of each colour can differ by one at most."""
    if tunnels:
        return True
    black = sum(1 for c in range(rows * cols) if c not in blocked and (c // cols + c % cols) % 2 == 0)
    white = rows * cols - len(blocked) - black
    return abs(black - white) <= 1


def generate_mech(seed: int, tier: str) -> MechPuzzle:
    rows, cols, start_clues, min_clues, max_walls, wall_pct, n_thimbles, n_tunnels, n_ribbons = MECH_TIERS[tier]
    rng = SplitMix64(seed)
    for _attempt in range(40):
        blocked = scatter(rows, cols, n_thimbles, rng, min_gap=3)
        if not parity_ok(rows, cols, set(blocked), n_tunnels):
            continue
        tunnels = []
        avoid = set(blocked)
        for _ in range(n_tunnels):
            ends = scatter(rows, cols, 2, rng, avoid=frozenset(avoid), min_gap=4)
            if len(ends) == 2:
                tunnels.append(tuple(ends))
                avoid |= set(ends)
        path = random_line(rows, cols, blocked, tunnels, rng)
        if path:
            break
    else:
        raise RuntimeError(f"no line for {tier} seed {seed}")
    partner = {}
    for a, b in tunnels:
        partner[a], partner[b] = b, a
    n_open = len(path)
    # Ribbons: on holes whose next step is a plain step (not a tunnel), spread out.
    arrows: dict[int, str] = {}
    candidates = [i for i in range(1, n_open - 1)
                  if path[i] not in partner and path[i + 1] not in partner]
    for _ in range(n_ribbons):
        if not candidates:
            break
        i = candidates.pop(rng.below(len(candidates)))
        arrows[path[i]] = direction_of(cols, path[i], path[i + 1])
        candidates = [j for j in candidates if abs(j - i) > 3]
    # Buttons: ends plus random interior positions, then make the solution unique.
    interior = [i for i in range(1, n_open - 1) if path[i] not in partner]
    picks = set()
    while len(picks) < min(start_clues - 2, len(interior)):
        picks.add(interior[rng.below(len(interior))])
    marked = {path[0], path[-1]} | {path[i] for i in picks}
    walls: set[tuple[int, int]] = set()
    for _ in range(500):
        sols, nodes = solve(rows, cols, renumber(path, marked), walls, blocked, arrows, tunnels, 2)
        if nodes is None:
            # Too open to decide: one more button near the middle of the line.
            free = [c for c in path if c not in marked and c not in partner]
            marked.add(free[len(free) // 2])
            continue
        alt = next((s for s in sols if s != path), None)
        if alt is None:
            break
        d = next(i for i in range(len(path)) if alt[i] != path[i])
        prev = alt[d - 1]
        plain = partner.get(prev) != alt[d] and direction_of(cols, prev, alt[d]) is not None
        if plain and n_ribbons and prev not in arrows and prev not in partner and rng.below(100) < 40:
            arrows[prev] = direction_of(cols, prev, path[d])
        elif plain and len(walls) < max_walls and rng.below(100) < wall_pct:
            walls.add(edge(prev, alt[d]))
        elif path[d] not in marked and path[d] not in partner:
            marked.add(path[d])
        elif alt[d] not in partner:
            marked.add(alt[d])
        else:
            marked.add(next(c for c in path[d:] if c not in marked and c not in partner))
    # Thin out interior buttons while the solution stays unique.
    order = [c for c in path[1:-1] if c in marked]
    for i in range(len(order)):
        j = i + rng.below(len(order) - i)
        order[i], order[j] = order[j], order[i]
    for cell in order:
        if len(marked) <= min_clues:
            break
        marked.discard(cell)
        sols, nodes = solve(rows, cols, renumber(path, marked), walls, blocked, arrows, tunnels, 2)
        if nodes is None or len(sols) != 1:
            marked.add(cell)
    clues = renumber(path, marked)
    sols, nodes = solve(rows, cols, clues, walls, blocked, arrows, tunnels, 2)
    assert nodes is not None and len(sols) == 1 and sols[0] == path, (tier, seed)
    p = MechPuzzle(rows, cols, clues, sorted(walls), sorted(blocked), arrows, [tuple(t) for t in tunnels], path, nodes)
    assert not valid_solution(p), valid_solution(p)
    return p


def encode(p: MechPuzzle, extra: dict) -> dict:
    out = {
        **extra,
        "r": p.rows,
        "c": p.cols,
        "clues": [[cell, k] for cell, k in sorted(p.clues.items(), key=lambda kv: kv[1])],
        "walls": [list(w) for w in p.walls],
        "sol": p.solution,
        "nodes": p.nodes,
    }
    if p.blocked:
        out["thimbles"] = p.blocked
    if p.arrows:
        out["ribbons"] = [[cell, d] for cell, d in sorted(p.arrows.items())]
    if p.tunnels:
        out["tunnels"] = [list(t) for t in p.tunnels]
    return out
