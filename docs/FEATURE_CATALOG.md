# Feature catalogue

**Value** is judged from user feedback where we have it, otherwise by us. **Effort:** S small, M medium, L large, XL very large. Phases are in [ROADMAP.md](ROADMAP.md).

## Core features from the brief

| Feature | Value | Effort | Phase | Note |
|---|---|---|---|---|
| Plants, photos, notes, tags | High | M | MVP | Only the name is required |
| Spaces with walking order | High | S | MVP | |
| Care rules of three kinds | High | M | MVP | |
| Planner with reasons | **Highest** | L | MVP | Main difference |
| Soil check that teaches | **Highest** | M | MVP | |
| Care round, bulk "done", undo, earlier day | High | M | MVP | |
| Calendar and history | High | M | MVP | |
| One daily reminder | High | M | MVP | |
| Encrypted backup, plain export | High | M | MVP | Moved into the MVP because lost data is a common complaint |
| Species profiles | High | L | MVP: 50, then more | Writing is the work, not the code |
| Journal, growth charts, before and after | Medium | M | 3 | Photos and measurements are stored from the MVP |
| Seasons and dormancy | High | M | MVP basic, 3 full | |
| Weather | Medium, high outdoors | M | 3 | |
| Symptom helper | Medium | L | 3 | |
| Species identification | Medium | M | 3 | |
| 2D map | Medium | M | 4 | |
| 3D, camera recognition, AR | Low, unproven | XL | 4, after tests | |
| Sensors | Medium for few | L | 5 | |

## Additional features

28 ideas, highest priority first.

| # | Feature | What it does, and the problem solved | Value | Effort | Needs | When | Privacy and upkeep |
|---|---|---|---|---|---|---|---|
| 1 | **Holiday mode** | Plans before a trip and lists plants that need a helper | High | S | Planner | MVP or 3 | None |
| 2 | **"All done except…"** | Enters a whole round in two taps | High | S | Round | MVP | None |
| 3 | **Plant sitter sheet** | Shares the plan as text or PDF with a friend who has no app | High | S | Planner | 3 | Contains only what the user picks |
| 4 | **QR pot labels** | Opens the right plant, sorts out look-alikes | Medium | S | Camera, printing | 3 | Code holds an ID, no name |
| 5 | **Home screen widget** | Today's round without opening the app | High | M | Native code | 3 | Can hide names |
| 6 | **Quarantine for new plants** | Weekly pest checks for about three weeks | Medium | S | Rules | 3 | None |
| 7 | **Feeding together with watering** | No extra watering for fertiliser | High | S | Planner | MVP | None |
| 8 | **Monsoon and drainage mode** | Pauses watering for uncovered plants, asks to check drainage | High in India | S | Spaces, later weather | 3 | None |
| 9 | **Propagation tracker** | Links cuttings to the mother plant, shows rooting time | Medium | M | Journal | 3 | None |
| 10 | **Local names** | Search in Hindi, Tamil, Telugu and more | High in India | M | Wikidata, reviewers | 3 | Names need checking |
| 11 | **Pet and child warning** | Shows known toxic plants by room | High | M | Reviewed data | 3 | Mistakes cause harm. "Unknown" is never "safe" |
| 12 | **Pest and treatment log** | Records treatment, reminds to repeat and check | Medium | M | Observations | 3 | No dosing advice |
| 13 | **Plant memorial and reasons** | Keeps history of dead plants, helps to learn why | Medium | S | Status | MVP basic | Kind wording |
| 14 | **Wishlist** | Plants to buy, with a check whether a room suits them | Medium | S | Species data | 3 | None |
| 15 | **Purchase history** | Shop, date, price | Low to medium | S | | 3 | Prices stay on the phone |
| 16 | **Repotting advice** | Suggests a check from pot size, age and faster drying | Medium | M | Learned rhythm | 3 | None |
| 17 | **Light helper** | Rough light level by camera, or a shadow test | Medium | M | Camera | 3 | Phones measure very differently, show levels only |
| 18 | **Harvest log** | Amounts from herbs and vegetables | Medium for gardeners | S | Events | 3 | None |
| 19 | **Seed box** | Seeds, year, sowing dates | Medium for gardeners | M | | 5 | None |
| 20 | **Supplies** | Fertiliser and soil in stock | Low | M | | 5 | More to maintain for the user |
| 21 | **Household sharing** | Who watered what | High for some | XL | Sync | 5 | Accounts or keys, other people's data |
| 22 | **Voice entry** | "Watered the balcony", through Siri or Android shortcuts | Medium | M | Native code | 5 | Uses the phone's speech service |
| 23 | **Questions in plain language** | "Why is my fern brown?" from own history | Medium | L | Language model, user key | 5 | Sends plant data to a provider, opt-in |
| 24 | **Companion planting, garden plan** | Beds, neighbours, rotation | Medium for gardeners | L | 2D map | 5 | Evidence for many pairings is weak |
| 25 | **Water use** | Estimated litres | Low | S | Amounts | 5 | Estimates only |
| 26 | **Home Assistant link** | Reads sensors, offers care state | Medium for few | L | Local network | 5 | Local only |
| 27 | **Knowledge pages** | Short guides: checking soil, repotting | Medium | M | Writers | 3 | Needs review |
| 28 | **Plant exchange** | Offer cuttings nearby | Low here | XL | Server, moderation | Not planned | Location, safety and spam |

**AI-written care plans** are not planned. The planner is exact and can explain itself. A language model could invent a watering plan, and nobody could check why.

## Suggested MVP additions

Numbers 2, 7 and 13 are small and answer clear complaints. Holiday mode comes next if time allows.
