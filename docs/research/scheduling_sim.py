"""Year-long simulation behind docs/SCHEDULING_ENGINE.md. Not app code.

Usage: python docs/research/scheduling_sim.py   (standard library only)

Each task has a window (earliest, ideal, latest) in days since it was last done.
The windows are made-up test values, not plant-care advice.
"""
import os
import random
import statistics as st
from concurrent.futures import ProcessPoolExecutor

DAYS, HORIZON, SESSION, ROOM = 364, 8, 1.5, 0.6
SETS = [[d for d in range(HORIZON) if m >> d & 1] for m in range(1 << HORIZON)]
KINDS = [(2, 3, 4), (3, 4, 5), (5, 7, 9), (5, 7, 9), (7, 10, 13), (10, 14, 18), (14, 21, 30)]


def home(n, rooms, seed):
    r = random.Random(seed * 100 + n)
    out = []
    for _ in range(n):
        k = r.choice(KINDS)
        out.append((r.randrange(rooms), *k, -r.randrange(k[1])))
    return out


def off(p, age, close):
    """Cost of distance from the ideal day. Early costs more: it overwaters."""
    x = (age - p[2]) / p[2]
    return 1.5 * close * -x if x < 0 else close * x


def reminders(ps, last, t, close):
    return [i for i, p in enumerate(ps) if t - last[i] >= p[2]]


def pull_forward(ps, last, t, close):
    due = any(t - last[i] >= p[2] for i, p in enumerate(ps))
    return [i for i, p in enumerate(ps) if due and t - last[i] >= p[1]]


def assign(ps, last, day, nxt, close):
    must, by_room = [], {}
    for i, p in enumerate(ps):
        age = day - last[i]
        if age < p[1]:
            continue
        if nxt - last[i] > p[3]:
            must.append(i)
        else:
            gain = off(p, age, close) - off(p, nxt - last[i], close)
            if gain < 0:
                by_room.setdefault(p[0], []).append((gain, i))
    rooms = {ps[i][0] for i in must}
    for room, items in by_room.items():
        if room in rooms or -sum(g for g, _ in items) > ROOM:
            must += [i for _, i in items]
    return must


def planner(ps, last0, t, close):
    best = None
    for days in SETS:
        last, cost, first, ok = list(last0), 0, [], True
        for k, d in enumerate(days):
            day, nxt = t + d, t + (days[k + 1] if k + 1 < len(days) else HORIZON)
            if any(day - last[i] > p[3] for i, p in enumerate(ps)):
                ok = False
                break
            do = assign(ps, last, day, nxt, close)
            if not do:
                ok = False
                break
            cost += SESSION + ROOM * len({ps[i][0] for i in do})
            cost += sum(off(ps[i], day - last[i], close) for i in do)
            for i in do:
                last[i] = day
            if d == 0:
                first = do
        end = t + HORIZON
        if not ok or any(end - 1 - last[i] > p[3] for i, p in enumerate(ps)):
            continue
        # Work still owed at the end counts, or postponing would look free.
        for i, p in enumerate(ps):
            cost += off(p, max(p[2], end - last[i]), close) + 0.15 * (end - last[i]) / p[2]
        if best is None or cost < best[0] - 1e-9:
            best = (cost, first)
    return best[1] if best else [i for i, p in enumerate(ps) if t - last0[i] >= p[3]]


POLICIES = {"reminders": reminders, "pull forward": pull_forward, "planner": planner}


def year(job):
    name, close, n, rooms, seed = job
    ps = home(n, rooms, seed)
    last = [p[4] for p in ps]
    days = visits = done = early = late = 0
    for t in range(DAYS):
        do = POLICIES[name](ps, last, t, close)
        for i in do:
            age = t - last[i]
            early += age < ps[i][1]
            late += age > ps[i][3]
            last[i] = t
        late += sum(t - last[i] > p[3] for i, p in enumerate(ps))
        days += bool(do)
        done += len(do)
        visits += len({ps[i][0] for i in do})
    return days / 52, visits / 52, done / 52, early, late


def main():
    rows = [("reminders", 0), ("pull forward", 0)] + [("planner", c) for c in (1, 2, 4, 8, 16)]
    jobs = [(name, c, n, r, s) for n, r in ((10, 3), (25, 5), (60, 8)) for name, c in rows for s in range(5)]
    with ProcessPoolExecutor(max(1, min(12, (os.cpu_count() or 2) // 2))) as pool:
        res = list(pool.map(year, jobs))
    print("| Plants | Policy | Closeness | Care days/wk | Room visits/wk | Waterings vs reminders | Outside window |")
    print("|---|---|---|---|---|---|---|")
    base = 0
    for k in range(0, len(jobs), 5):
        name, c, n, *_ = jobs[k]
        m = [st.mean(x[j] for x in res[k:k + 5]) for j in range(5)]
        base = m[2] if name == "reminders" else base
        print(f"| {n} | {name} | {c or '-'} | {m[0]:.1f} | {m[1]:.1f} | {100 * (m[2] / base - 1):+.0f}% | {m[3] + m[4]:.0f} |")


if __name__ == "__main__":
    main()
