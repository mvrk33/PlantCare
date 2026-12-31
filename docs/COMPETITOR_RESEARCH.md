# Competitor research

Researched 31 December 2026.

**How far to trust this.** User feedback comes from about 2,800 US App Store reviews (2018 to December 2026) in Apple's public feeds. The feeds mix recent and "most helpful" reviews, so they are not a fair sample, and counts are keyword matches. No Reddit threads could be reached and no Google Play reviews were read. "Not found" means not found, not missing. Prices are from US listings and change often.

Review codes such as *Planta 2026-10-20* point to the feed for that app: [Planta](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1410126781/sortby=mosthelpful/json), [PictureThis](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1252497129/sortby=mosthelpful/json), [Greg](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1512912236/sortby=mosthelpful/json), [Plantum](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1476047194/sortby=mosthelpful/json), [Blossom](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1487453649/sortby=mosthelpful/json), [Plant Parent](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1612792132/sortby=mosthelpful/json), [Gardenize](https://itunes.apple.com/us/rss/customerreviews/page=1/id=1118448120/sortby=mosthelpful/json). Pages 1 to 5 were read, sorted both ways.

## What this means for PlantCare

1. **Grouping care into a few days is wanted, and nobody was found who explains it.** Twiglet already advertises grouped days, so the idea is not unique. Showing why a plant moved, how far it may move and which plants do not fit was not found anywhere.
2. **"Check the soil" must be data, not advice.** The answer should visibly change the plan, and must not turn into nagging.
3. **Trust is a feature.** Billing, locked data and lost collections cause the angriest reviews.
4. **Demand for 3D and AR is thin.** People ask for rooms. A few ask for a flat map.
5. **OpenPlants is a close open-source neighbour.** PlantCare needs the points below to justify a separate project.

## Commercial apps

| App | How watering is planned | Rooms and sharing | Other features | Price found |
|---|---|---|---|---|
| [Planta](https://apps.apple.com/us/app/planta-complete-plant-care/id1410126781) | [Plant, light, window distance, pot, soil, season](https://getplanta.com/article/how-does-planta-know-when-my-plant-needs-water), and [local weather](https://support.getplanta.com/how-does-planta-use-weather-data-to-give-accurate-care-advice/) | Sites, shared care | Identification, diagnosis, light meter, journal | $17.99 to $47.99 a year |
| [PictureThis](https://apps.apple.com/us/app/picturethis-plant-identifier/id1252497129) | Reminders; method not found | Family plan | Identification, diagnosis, light meter | $39.99, family $49.99 |
| [Greg](https://apps.apple.com/us/app/id1512912236) | Species, size, home conditions | Users ask for rooms and sharing | Identification, community | $29.99 a year |
| [Plantum](https://apps.apple.com/us/app/-/id1476047194) | Schedules, water calculator | A user asks for groups | Identification, diagnosis, journal | $6.99 to $59.99 |
| [Blossom](https://apps.apple.com/us/app/blossom-plant-care-guide/id1487453649) | Calculator by plant and pot | Collections by room | Identification, diagnosis | $59.99 to $79.99 a year |
| [Plant Parent](https://apps.apple.com/us/app/id1612792132) | "Smart" reminders | Family tier | Identification, diagnosis, light meter | $29.99, lifetime $59.99 |
| [Gardenize](https://apps.apple.com/us/app/id1118448120) | Manual reminders | Areas | Event log; export is paid | $34.99 a year |
| [Plant Daddy](https://apps.apple.com/us/app/plant-daddy-water-reminders/id1497476884) | Interval set by the user | Location field | No account, no advice, on purpose | 4 plants free, $3.99 once |
| [Twiglet](https://play.google.com/store/apps/details?id=app.twiglet) | **Groups watering onto a few fixed days** | Not found | Identification, holiday mode, data download | Not found |

- Full offline use was not found stated for the first six. Free limits were rarely published.
- Hardware sensors and room maps were not found in any of these.
- Free identification without ads: [Flora Incognita](https://floraincognita.com/faq) and [Pl@ntNet](https://apps.apple.com/us/app/-/id600547573).

## Open-source projects

| Project | Licence, stack | State | Notes |
|---|---|---|---|
| **[OpenPlants](https://github.com/domai-tb/OpenPlants)** | AGPL-3.0, Flutter | Very active | See below |
| [HortusFox](https://github.com/danielbrendel/hortusfox-web) | MIT, PHP | Very active, 1,700 stars | Needs a server. Locations, tasks, inventory, QR codes |
| [Plant-it](https://github.com/MDeLuise/plant-it) | GPL-3.0, Dart | Slowed down | Logs care, gives no advice on purpose |
| [Water Me](https://github.com/abertschi/water-me) | GPL-3.0, Flutter | Last change April 2024 | Local interval reminders |
| [My Plants](https://github.com/benmotyka/myplants-app) | AGPL-3.0, React Native | August 2026 | Needs a server |
| [HappyPlants](https://github.com/morkro/happy-plants) | BSD-3, Vue | Stalled in 2021 | |
| [WatchFlower](https://github.com/emericg/WatchFlower) | GPL-3.0, C++ | Active | Bluetooth soil sensors without an account |
| [Home Assistant Plant Monitor](https://github.com/Olen/homeassistant-plant) | GPL-3.0, Python | Active | Sensor thresholds, dry-soil forecast |
| [Adaptive Plant](https://github.com/Big-Xan/adaptive_plant) | MIT, Python | Active | Interval learns from snoozing. Moves feeding onto a watering day |

### OpenPlants compared

Read directly in its source on 31 December 2026.

| | OpenPlants | PlantCare plan |
|---|---|---|
| Watering | One interval: user or species value × month factor | A window with earliest, ideal and latest day |
| Soil state | Does not change the interval | Each check adjusts the plan |
| Grouping by day or room | Not found | Core feature, with reasons shown |
| Backup or export | Not found | In the MVP |
| Storage | Key-value preferences and files | SQLite with tested migrations |
| Species data | 24 species | 50 reviewed profiles in the MVP, 150 to 300 later, each fact with a source |
| Identification | On-device model, downloaded on request | Later, and optional |
| Licence | AGPL-3.0 | MIT |

**Its code cannot be copied into an MIT app.** Contributing the planner there was considered. PlantCare stays a separate app because of its engine, its focus on data safety, and the shared look with Spendlight and Event Counter.

## What users say

| Theme | Strength | Evidence |
|---|---|---|
| Reminders and history take the load off | Strong | "I can just water the ones I have scheduled that day" (*Planta 2025-07-27*) |
| Trials and billing | Very strong | Money words appear in 157 of 272 one- and two-star Blossom reviews and 136 of 226 for Plantum |
| Schedules that overwater | Strong | "overwatered a few plants following the schedule, resulting in root rot" (*Planta 2026-10-20*). Others praise Planta for stopping overwatering |
| Feeding adds a second watering | Moderate | *Planta 2026-08-31, 2026-11-18* |
| Fewer, chosen days | Moderate, few but clear | "permanently consolidate my tasks down to a selection of days I choose… Planta could advise if this is enough days" (*Planta 2022-07-29*). "every single day I have a massive list" (*2026-05-13*) |
| Too many alerts | Moderate | About 40 status requests made one person ignore the app and quit (*Planta 2025-05-21*) |
| Lost collections | Moderate | "All 100+ of my plants are just gone" (*Planta 2026-03-29*) |
| Price rises and shutdowns | Strong | Blossom from about $20 to $70 (*2024-03-06*). Greg's reminders became paid (*2025-06-16*). [Vera disappeared](https://insightweeds.com/vera-plant-care-app-disappears-appstore/). [Parrot closed its sensor servers](https://www.mac4ever.com/actu/152626_malgre-les-promesses-parrot-ferme-les-serveurs-du-flower-power) |
| Offline and privacy asked for by name | Weak to moderate | *Plantum 2022-08-16, Greg 2026-12-10* |

**Evidence against our own ideas**
- Some people credit staggered schedules for healthier plants (*Planta 2019-08-24, Greg 2022-09-15*). So grouping must be adjustable and can be turned off.
- With about 100 plants, being asked again every two days was called "obnoxious" (*Planta 2024-06-22*). Someone else said the same feature cut daily checks from 15 plants to 3 to 5 (*2024-07-21*). So checks must be spaced by what was learned.

## Patterns

**Adopt:** one message a day; care by room; "all done except…"; entering care for an earlier day; undo; feeding as part of a watering; holiday mode; a manual override everywhere.

**Avoid:** paid access to existing data; forced accounts; misting and cleaning tasks switched on by default; fixed snooze lengths; "your plant might be sick" after a snooze; a diagnosis of "over- or underwatered".
