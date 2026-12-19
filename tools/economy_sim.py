# Needle economy model (notes/economy.md). Not data: the player types are assumptions.
# Run: python3 tools/economy_sim.py
import random, statistics as st
def needles_at(n):
    return 1 if n==3 else 2 if n==5 else 3 if (n>=10 and n%10==0) else 0
TYPES = {  # p_stuck, mean needles when stuck, p_tangle (no needles), p_restore (thread>=3)
  'Usta':    (0.05, 1.5, 0.15, 0.30),
  'Orta':    (0.15, 2.0, 0.30, 0.40),
  'Rahat':   (0.35, 3.0, 0.45, 0.50),
}
def run(t, rule, rng, levels=range(50,150)):
    ps, mn, pt, pr = TYPES[t]
    thread=0; earned_thread=0; earned_boss=0; spent=0; gold=0; ads=0; maxthr=0
    for L in levels:
        boss = L%10==0; vhard = L%30==0
        stuck = rng.random() < ps*(2.0 if boss else 1.0)
        hints = 0
        if stuck:
            hints = 1
            while rng.random() > 1/mn: hints += 1
        spent += hints
        tangle = rng.random() < pt*(0.5 if hints else 1.0)*(1.3 if boss else 1.0)
        restored = False
        if tangle and not boss and thread>=3 and rng.random()<pr:
            restored=True; ads+=1; tangle=False
        assisted = hints>0 or restored
        # boss bonus
        bonus = (2 if vhard else 1) if boss else 0
        if rule=='old':
            earned_boss += bonus
            clean = (not tangle) or boss
            gold += clean
            if boss or not tangle:
                thread+=1; earned_thread += needles_at(thread)
            else: thread=0
        else:
            if not hints: earned_boss += bonus
            clean = (not assisted) and ((not tangle) or boss)
            gold += clean
            if tangle and not boss: thread=0
            elif assisted:
                if rule=='break': thread=0
                # freeze: unchanged
            else:
                thread+=1; earned_thread += needles_at(thread)
        maxthr=max(maxthr,thread)
    chapter = 100/24*3
    return dict(thread=earned_thread, boss=earned_boss, spent=spent, gold=gold, net=earned_thread+earned_boss+chapter-spent, restores=ads, maxthr=maxthr)
rng=random.Random(7)
print(f"{'tip':6} {'kural':7} {'iplik':>6} {'boss':>5} {'harcanan':>8} {'net':>6} {'altın dikiş':>11} {'max iplik':>9} {'geri al reklam':>14}")
for t in TYPES:
    for rule in ['old','freeze','break']:
        rs=[run(t,rule,rng) for _ in range(4000)]
        m=lambda k: st.mean(r[k] for r in rs)
        print(f"{t:6} {rule:7} {m('thread'):6.1f} {m('boss'):5.1f} {m('spent'):8.1f} {m('net'):6.1f} {m('gold'):11.1f} {m('maxthr'):9.1f} {m('restores'):14.1f}")
