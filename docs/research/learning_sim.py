"""Does the soil-check rule in docs/SCHEDULING_ENGINE.md find a plant's real rhythm? Not app code."""
import random
import statistics as st


def run(start_ratio, true_days, seed, step=0.3, cycles=20):
    r = random.Random(seed)
    first = ideal = true_days * start_ratio
    errors, checks, very_dry = [], 0, 0
    for _ in range(cycles):
        dries = true_days * r.gauss(1, 0.12)  # weather and habits vary
        age, was_moist = max(1, round(ideal)), False
        while True:
            checks += 1
            if age >= 0.85 * dries:
                break
            was_moist = True
            age += max(1, round(0.25 * ideal))
        if age > 1.2 * dries:
            very_dry += 1
            target = 0.8 * age
        else:
            target = age if was_moist else ideal
        ideal += step * (target - ideal)
        ideal = min(max(ideal, first / 3), first * 3)
        errors.append(abs(ideal - true_days) / true_days)
    return errors, checks / cycles, very_dry


print("| Start value | Error at start | after 3 | after 6 | after 12 waterings | Checks per watering | Very dry in 20 |")
print("|---|---|---|---|---|---|---|")
for ratio in (0.5, 0.75, 1.0, 1.5, 2.0):
    res = [run(ratio, t, s) for t in (4, 7, 14, 25) for s in range(200)]
    e = [st.mean(x[0][k] for x in res) for k in (2, 5, 11)]
    print(f"| {ratio:g}x the real rhythm | {abs(ratio-1):.0%} | {e[0]:.0%} | {e[1]:.0%} | {e[2]:.0%} | "
          f"{st.mean(x[1] for x in res):.1f} | {st.mean(x[2] for x in res):.1f} |")
