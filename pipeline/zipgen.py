"""Level generator for SNAKEDOKU (path puzzles: one line, numbers in order, fill every cell).

Deterministic: the same seed always yields the same puzzle (SplitMix64, fixed neighbour
order, no hash-set iteration). Every puzzle is verified to have exactly one solution.
"""
from __future__ import annotations

from dataclasses import dataclass, field

MASK = (1 << 64) - 1


class SplitMix64:
    def __init__(self, seed: int) -> None:
        self.state = seed & MASK

    def next(self) -> int:
        self.state = (self.state + 0x9E3779B97F4A7C15) & MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31)

    def below(self, n: int) -> int:
        return self.next() % n


@dataclass
class Puzzle:
    rows: int
    cols: int
    clues: dict[int, int]          # cell -> number (1..K)
    walls: list[tuple[int, int]]   # (a, b) with a < b, adjacent cells
    solution: list[int]            # cell order, solution[0] is clue 1
    nodes: int = 0                 # solver nodes for the uniqueness proof (difficulty signal)
    meta: dict = field(default_factory=dict)


def neighbours(rows: int, cols: int, cell: int) -> list[int]:
    r, c = divmod(cell, cols)
    out = []
    if r > 0:
        out.append(cell - cols)
    if c < cols - 1:
        out.append(cell + 1)
    if r < rows - 1:
        out.append(cell + cols)
    if c > 0:
        out.append(cell - 1)
    return out


def edge(a: int, b: int) -> tuple[int, int]:
    return (a, b) if a < b else (b, a)


def random_hamiltonian_path(rows: int, cols: int, rng: SplitMix64) -> list[int]:
    n = rows * cols
    if rng.below(2) == 0:
        path = [r * cols + (c if r % 2 == 0 else cols - 1 - c) for r in range(rows) for c in range(cols)]
    else:
        path = [(r if c % 2 == 0 else rows - 1 - r) * cols + c for c in range(cols) for r in range(rows)]
    pos = [0] * n
    for i, cell in enumerate(path):
        pos[cell] = i
    nbr = [neighbours(rows, cols, i) for i in range(n)]
    for _ in range(n * n):
        if rng.below(2) == 0:
            head = path[0]
            cand = nbr[head]
            i = pos[cand[rng.below(len(cand))]]
            if i == 1:
                continue
            path[0:i] = path[i - 1::-1]
            for k in range(i):
                pos[path[k]] = k
        else:
            tail = path[-1]
            cand = nbr[tail]
            j = pos[cand[rng.below(len(cand))]]
            if j == n - 2:
                continue
            path[j + 1:] = path[:j:-1]
            for k in range(j + 1, n):
                pos[path[k]] = k
    return path


def solve(rows: int, cols: int, clues: dict[int, int], walls: set[tuple[int, int]], limit: int = 2):
    """Return (solutions, nodes). Stops after `limit` solutions."""
    n = rows * cols
    adj = [[v for v in neighbours(rows, cols, u) if edge(u, v) not in walls] for u in range(n)]
    number = [0] * n
    for cell, k in clues.items():
        number[cell] = k
    last = max(clues.values())
    start = next(c for c, k in clues.items() if k == 1)
    end = next(c for c, k in clues.items() if k == last)
    visited = [False] * n
    path = [start]
    visited[start] = True
    sols: list[list[int]] = []
    nodes = 0

    def dead(head: int) -> bool:
        remaining = n - len(path)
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
        # connectivity of the unvisited region from the head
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

    def dfs(head: int, want: int) -> None:
        nonlocal nodes
        nodes += 1
        if len(path) == n:
            if head == end:
                sols.append(path.copy())
            return
        for v in adj[head]:
            if visited[v]:
                continue
            k = number[v]
            if k and k != want:
                continue
            if v == end and len(path) + 1 != n:
                continue
            visited[v] = True
            path.append(v)
            if not dead(v):
                dfs(v, want + 1 if k else want)
            path.pop()
            visited[v] = False
            if len(sols) >= limit:
                return

    dfs(start, 2)
    return sols, nodes


TIERS = {
    # name: (rows, cols, start clues, min clues, max walls, wall chance %)
    "intro": (5, 5, 10, 8, 0, 0),
    "easy": (6, 6, 12, 9, 0, 0),
    "medium": (7, 7, 12, 7, 2, 30),
    "hard": (8, 8, 12, 6, 4, 45),
}


def renumber(path: list[int], marked: set[int]) -> dict[int, int]:
    out = {}
    k = 0
    for cell in path:
        if cell in marked:
            k += 1
            out[cell] = k
    return out


def generate(seed: int, tier: str) -> Puzzle:
    rows, cols, start_clues, min_clues, max_walls, wall_pct = TIERS[tier]
    rng = SplitMix64(seed)
    n = rows * cols
    path = random_hamiltonian_path(rows, cols, rng)
    # initial checkpoints: ends + random interior positions
    interior = list(range(1, n - 1))
    for i in range(start_clues - 2):
        j = i + rng.below(len(interior) - i)
        interior[i], interior[j] = interior[j], interior[i]
    marked = {path[0], path[-1]} | {path[p] for p in interior[: start_clues - 2]}
    walls: set[tuple[int, int]] = set()
    # make unique
    while True:
        sols, _ = solve(rows, cols, renumber(path, marked), walls, 2)
        alt = next((s for s in sols if s != path), None)
        if alt is None:
            break
        d = next(i for i in range(n) if alt[i] != path[i])
        if len(walls) < max_walls and rng.below(100) < wall_pct:
            # alt steps P[d-1] -> alt[d]; that edge is never on the true path
            walls.add(edge(alt[d - 1], alt[d]))
        elif path[d] not in marked:
            marked.add(path[d])
        else:
            # P[d] is numbered and alt reaches it later: numbering alt[d] (later on P)
            # makes alt meet a higher number first, so alt is ruled out
            marked.add(alt[d])
    # thin out interior checkpoints while the solution stays unique
    order = [c for c in path[1:-1] if c in marked]
    for i in range(len(order)):
        j = i + rng.below(len(order) - i)
        order[i], order[j] = order[j], order[i]
    for cell in order:
        if len(marked) <= min_clues:
            break
        marked.discard(cell)
        sols, _ = solve(rows, cols, renumber(path, marked), walls, 2)
        if len(sols) != 1:
            marked.add(cell)
    clues = renumber(path, marked)
    sols, nodes = solve(rows, cols, clues, walls, 2)
    assert len(sols) == 1 and sols[0] == path
    return Puzzle(rows, cols, clues, sorted(walls), path, nodes)
