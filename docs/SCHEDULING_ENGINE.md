# Scheduling engine

Turns the needs of many plants into a few sensible care rounds. Plain Dart, no network, no AI, same input always gives the same plan.

## Principles

1. **The plant sets the limits, the person sets the preferences.** No preference can move care outside a plant's window.
2. **Watering early to group plants is as much a risk as watering late.** The brief only warns against delay. Overwatering harms roots, and [Virginia Tech](https://www.pubs.ext.vt.edu/content/dam/pubs_ext_vt_edu/spes/spes-804/SPES-804.pdf) concludes that it is better to underwater than to overwater.
3. **Plan checks, not water.** Extension services advise against fixed calendars: [Illinois](https://extension.illinois.edu/houseplants/watering) says they usually do not work, and the [RHS](https://www.rhs.org.uk/plants/types/houseplants/growing-guide) says to check first. Grouping checks is safe. Grouping water on wet soil is not.
4. **Every decision can be explained** in one sentence.
5. **A person's answer beats every calculation.**

## Kinds of rule

| Rule | Example | Window | Counted from |
|---|---|---|---|
| `weekdays` | Every Monday and Thursday | Exactly those days. Never moved | The calendar |
| `interval` | Every 5 days | Set by the user, such as 4 to 6 | The last time it was done |
| `check` | When the top 3 cm are dry | Learned, wide at first | The last time it was done, and soil checks |

**Seasons** are not a fourth kind. They change a rule: a factor per month, or a pause. The user can also confirm a state (growing, slow, dormant), because dormancy depends on the species. In [tuberous houseplants](https://yardandgarden.extension.iastate.edu/how-to/bulbs-well-suited-houseplants) dryness usually triggers it, not cold. Months from northern guides are not applied to Indian plants.

New plants with a known species start with `check`. Everything can be overridden.

## The window

Each rule gives three numbers in days since the last time: **earliest, ideal, latest**.

```
ideal    = base for the dryness class × pot × light × season × learned × weather
earliest = ideal × (1 − early)      latest = ideal × (1 + late)
all rounded towards ideal, at least 1 day
```

| Dryness class | First check after | Early, late | Examples |
|---|---|---|---|
| Evenly moist | 2 days | 0%, 0%. Never moved for grouping | [Maidenhair fern, fittonia, prayer plant](https://missouribotanicalgarden.org/gardens-gardening/your-garden/help-for-the-home-gardener/advice-tips-resources/visual-guides/how-to-water-indoor-plants) |
| Top 2 to 3 cm dry | 4 days | 20%, 20% | Pothos, most foliage plants |
| Half dry | 7 days | 20%, 30% | To be reviewed per species |
| Fully dry | 12 days | 0%, 40%. Never early | Cacti, succulents, snake plant |

**The days and factors are starting guesses by us, not published values.** No source gave a safe delay in days per species. They only decide when the first check happens, after which the plant's own history takes over. They need review by someone with plant knowledge before release.

**How the plant grows** sets where learning starts:

| It grows | First check | Why |
|---|---|---|
| In a pot | As above | |
| Hanging | × 0.6 | Dries [faster than any other container](https://planttalk.colostate.edu/topics/annuals-perennials/1078-hanging-baskets/), and may need [a daily check](https://yardandgarden.extension.iastate.edu/faq/how-often-should-i-water-plants-hanging-baskets) in summer |
| In the ground | × 1.5 | Better watered [slowly, deeply and infrequently](https://yardandgarden.extension.iastate.edu/how-to/watering-tips-garden-lawn-and-landscape). [New plants need more](https://extension.psu.edu/garden-myths-watering), so the app says that |
| In water | No soil check, fresh water every 7 days | Growers advise [about once a week](https://www.epicgardening.com/pothos-in-water/). No university source was found |

The sources give the direction. The factors are ours. When a plant moves, for example from a pot into the ground, its history stays but no longer teaches: the rhythm is learned anew.

| Factor | Direction ([Virginia Tech](https://www.pubs.ext.vt.edu/content/dam/pubs_ext_vt_edu/spes/spes-804/SPES-804.pdf)) | Allowed range |
|---|---|---|
| Pot | Small and terracotta dry faster. Large, plastic and glazed dry slower | 0.7 to 1.3 |
| Light and heat | More means faster | 0.7 to 1.3 |
| Season or growth state | Slow growth needs less water | 0.6 to 2.0 |
| Weather, outdoor only | Relative to that place's usual | 0.7 to 1.3 |

All factors together stay between 0.5 and 2.0. Many small guesses must not add up to a wild one.

## Learning from checks

After a check the user taps **Still moist** (the first row below) or **Dry, watered**. *Very dry* is in the menu, and watering a whole room at once counts as no answer about the soil.

| Answer | Today | Learned |
|---|---|---|
| Wet or damp | No water. Check again after a quarter of the interval, at least 1 day | Plant needs longer, once it is finally dry |
| Dry | Water | Interval confirmed, or moved towards the real number of days |
| Very dry, drooping with dry soil | Water now | Target is 80% of the days that passed |
| Watered, no soil answer | Recorded | Nothing learned |

`ideal = ideal + 0.3 × (target − ideal)`, never below a third or above three times the start value. Rain, holidays and repotting pause learning. Repotting and moving to another room lower the confidence, and checks come closer together again.

**Tested** in a simulation of four plant rhythms (4 to 25 days) with 12% natural variation ([learning_sim.py](research/learning_sim.py)):

| Start value | Error after 3 waterings | After 6 | After 12 | Times very dry in 20 |
|---|---|---|---|---|
| Half the real rhythm | 21% | 11% | 5% | 1.0 |
| Three quarters | 11% | 7% | 5% | 1.2 |
| Exactly right | 2% | 3% | 4% | 1.9 |
| Twice the real rhythm | 66% | 39% | 12% | 11.0 |

**So a new plant starts at the short end.** That costs a few extra checks. Starting too long is corrected slowly and leaves the plant dry many times. This is a model with invented plants, so the rule must also be tried at home before release.

**Wilting never means "water now" by itself**, because [overwatered plants wilt too](https://extension.illinois.edu/houseplants/watering). The app asks about the soil first.

## Planning rounds

The planner looks 8 days ahead. That leaves 256 possible sets of care days, few enough to try every one.

```
for each set of care days in the next 8 days:
    reject it if any plant would pass its latest day
    on each care day, for each plant whose window is open:
        do it if it cannot wait for the next care day
        do it if today is closer to ideal, and the room is visited anyway or is worth a visit
    cost = care days × 1.5 + room visits × 0.6
         + closeness × distance from ideal (early costs 1.5 times as much as late)
         + care still owed at the end
take the cheapest set, show today's part, plan again after every change
```

**A round only waits so that plants can join up.** If every plant in it is past its ideal day, and the day before was free, the set is rejected. Otherwise a lone plant would be put off, only because that means less water.

| User setting | Effect |
|---|---|
| **Fewer days ↔ Closer to ideal** | Three steps: closeness 2, 4 (default), 16 |
| Days I cannot do | Avoided at a high cost, never at a plant's cost |
| Rooms and their order | Order of the round |
| Grouping off | Each plant on its ideal day |

If every set is rejected, because the free days are too few, the planner uses a forbidden day and says so: *"The fern needs care on Tuesday. Your days do not cover it."* It never fails silently.

`weekdays` rules are fixed points. Other plants may join them, but they never move.

### Result

A simulated year, averaged over 5 random homes per row, with invented windows ([scheduling_sim.py](research/scheduling_sim.py)):

| Plants | Method | Care days a week | Room visits a week | Waterings compared with reminders |
|---|---|---|---|---|
| 10 | Separate reminders | 5.5 | 8.4 | |
| 10 | Simple grouping | 2.4 | 6.2 | +19% |
| 10 | **Planner, default** | **2.1** | **5.2** | **−3%** |
| 25 | Separate reminders | 6.9 | 18.2 | |
| 25 | Simple grouping | 3.3 | 14.3 | +23% |
| 25 | **Planner, default** | **3.1** | **10.5** | **−3%** |
| 60 | Separate reminders | 7.0 | 38.7 | |
| 60 | Simple grouping | 3.5 | 26.7 | +26% |
| 60 | **Planner, default** | **4.6** | **25.3** | **−1%** |
| 60 | Planner, fewer days | 2.9 | 17.8 | −3% |

- No method left a plant's window. "Simple grouping" means doing every open plant whenever one is due. It looks good and **quietly adds about a fifth more water**, so it is not used.
- "Fewer days" (closeness 2) used 3 to 9% less water than ideal, always inside the windows. The app says so next to the setting. Closeness 1 used 10% less and is not offered.
- These are simulations. Real homes will differ.
- The app's own planner in Dart is tested the same way (`test/domain/planner_year_test.dart`): 5.6 → 2.0 care days a week for 10 plants, 6.9 → 2.8 for 25 and 7.0 → 4.7 for 60, with 1 to 4% fewer waterings.

### The example in the brief

Plant D needs water every day, so every day is a care day and no planner can change that. Daily plants are therefore shown as a short **daily round**, and the planner groups the others onto as few of those days as is sensible. Without this, one seedling would make the plan look useless.

## Weather (later, optional)

- Only for spaces marked outdoor. Covered spaces get temperature and humidity, but no rain.
- Drying is compared with that place's own recent average, using reference evapotranspiration (ET0). It only makes checks earlier or later. ET0 describes [grass in large fields](https://www.fao.org/4/x0490e/x0490e04.htm), and [measured pots differ widely](https://www.ccfruitandnuts.ucanr.edu/sites/default/files/2024-09/402462.pdf), so it is never turned into litres.
- **Rain postpones and asks for a check. It never counts as watered**, because [light rain rarely wets a pot deeply](https://www.rhs.org.uk/container-gardening/how-to-water-containers).
- Several rainy days: "Check that pots drain" replaces watering for uncovered plants.
- Expected heat can bring a check forward, but not before `earliest`. The [RHS](https://www.rhs.org.uk/container-gardening/how-to-water-containers) notes that pots may need water daily in hot, dry spells.
- A forecast older than 48 hours is ignored.

## Other care

| Care | Rule | Joins a round | Depends on |
|---|---|---|---|
| Fertilise | [Every 1 to 2 months in growth](https://hort.extension.wisc.edu/articles/houseplant-care/), following the label | Always **together with** a watering, never as an extra one | Not while dormant, not within 4 weeks after repotting (our default, to be reviewed) |
| Repot | [Every 2 to 3 years](https://www.rhs.org.uk/plants/types/houseplants/growing-guide), better by signs such as roots at the surface | On a free day | Not in flower or dormancy |
| Pest check | New plants [weekly](https://ipm.ucanr.edu/legacy_assets/pdf/pestnotes/pnhouseplantproblems.pdf), others part of watering | Yes | Suggest [about three weeks apart from others](https://extension.colostate.edu/resource/managing-houseplant-pests) for new plants |
| Prune, clean, rotate, harvest | Interval | Wide window, joins easily | Season |

Off until the user wants them, except watering. Misting and cleaning are never switched on by default.

## States

| State | Meaning |
|---|---|
| Scheduled | A `weekdays` or `interval` rule says so |
| Suggested | The app expects it, from a `check` rule or weather |
| Observed | Water arrived without a person confirming, such as from a sensor |
| Confirmed | A person said it was done. **Only this resets the clock by itself** |
| Postponed | Moved by a person. The app says if this passes the latest day |
| Skipped | Not needed this time. The next window counts from today |

After `latest` has passed, the plant is at the top of every day until the user answers. There is one message a day at most, however many plants wait.

## Explanations

Each planned item stores why it is there:

- "Usually dry after 6 days. Last watered on Tuesday."
- "One day early, because you are on the balcony anyway."
- "Could wait until Friday."
- "Check first. It rained 12 mm yesterday."

## Holiday mode

The user gives two dates. The planner puts a round just before leaving for plants whose window is open, and lists those that will pass their latest day while the user is away. It says plainly that they need a helper, and can share the list as text. It does not suggest watering more to make it last.

## Interface

```dart
CarePlan planCare({
  required List<CareItem> items,      // rule, room, state this morning and now
  required CalendarDay today,         // passed in, never read from the clock
  PlanPreferences preferences,        // closeness, blocked days, room order
});
```

Today's round is always worked out from the state **this morning**. Answers only tick it off and change the days that follow. So finishing one plant can never add or remove another.

`replay` turns the history into the state and the learned rhythm. Nothing learned is stored, so correcting an old entry also corrects what was learned from it.

Beyond 8 days, the calendar shows an estimate, drawn lighter and called "likely". `outlook` makes it by planning on, as if every round were done in time.

## Tests before release

- For 10,000 random homes: nothing before `earliest`, nothing after `latest` unless reported, `weekdays` never moved.
- Same input, same plan. The order of plants does not matter.
- Finishing today's round never adds another item for today.
- Waterings over a simulated year stay within 5% of ideal at the default setting.
- Late watering, watering twice, a changed clock, a time-zone change and 29 February.
- 300 plants planned in under 50 ms on a low-cost phone. The simulation took about 6 ms for 60 plants in Python on a PC.
- At home: at least 15 real plants for 6 weeks before the first public release.
