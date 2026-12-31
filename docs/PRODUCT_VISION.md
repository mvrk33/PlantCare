# Product vision

**PlantCare turns many plants into a few calm care rounds, and learns each plant's own rhythm.** It is free, open source, and works without an account or the internet.

## The problem

- Reminder apps treat each plant alone. With 25 plants, there is something to do almost every day.
- Fixed schedules overwater, because soil dries at a different speed in every pot, room and season.
- People lose years of plant history when an app raises its price, closes or fails.

## Relation to OpenPlants

PlantCare is a separate project. OpenPlants is a good app with other goals, and its AGPL code is not used here.

## Who it is for

| Person | Has | Needs |
|---|---|---|
| **Beginner** | 1 to 8 plants, worried about doing it wrong | One clear answer today |
| **Collector**, the main audience | 15 to 100 plants in several rooms | Fewer care days, quick entry, history |
| **Balcony and terrace gardener**, often in India | Pots in sun, heat and monsoon | Weather and drainage, local plants and names |
| **Household**, later | Shared plants | Knowing who already watered |

## What makes it different

1. **A planner with reasons.** Grouped rounds, never outside a plant's safe window, and it says why.
2. **It learns from the soil.** Three taps, Wet, Damp or Dry, replace guesses.
3. **Your data stays yours.** Local, encrypted backup, open export, free forever.
4. **Honest knowledge.** Sources for facts, "not known" where it is not, possible causes and no diagnosis.
5. **Plants of Indian homes** and a monsoon that counts as a season.

The first point was not found with explanations in any app we looked at. Points 2 and 3 exist in part elsewhere. See [COMPETITOR_RESEARCH.md](COMPETITOR_RESEARCH.md).

## Ideas that changed during research

| Idea in the brief | Recommendation | Reason |
|---|---|---|
| Group plants, never delay care | Also never water early to group | Simple grouping added 19 to 26% more waterings in our simulation |
| Watering tasks | Soil checks that may lead to watering | Extension services advise against fixed calendars |
| AI finds diseases in photos | Questions plus care history, photo as a help | Accuracy fell from 99% to 31% outside the lab |
| Camera recognises each plant | QR labels first, later three suggestions | No proof that it works as plants grow |
| 3D and AR as a main feature | Rooms, then a 2D map, the rest only after tests | Hardly anyone asks for it |
| Large plant database | 50 good profiles, then 150 to 300 | No free, reliable care database exists |
| Shared infrastructure for three apps | Shared habits and design first, no shared code yet | A common package slows down all three |

## Principles

- Useful on the first day with one plant and no species chosen.
- One message a day at most.
- Never blame the user.
- Nothing leaves the phone unasked.
- Existing data is never locked.
- What works stays simple. New features have to earn their place.

## Not planned

Social network, shop, advertisements, subscriptions, pesticide dosing, plant or mushroom edibility advice, automatic watering without a person.

## How we will know it works

No tracking is built in, so these come from testers and GitHub.

| Question | Goal for the first public version |
|---|---|
| Does it save effort? | Testers with 15 or more plants have at least 40% fewer care days than with separate reminders |
| Do they trust it? | 8 of 12 testers still use it after 6 weeks |
| Is it quick? | A round of 10 plants is entered in under 30 seconds |
| Is it safe? | No lost data. No plant harmed by following the plan, as judged by testers |

## The family of apps

Spendlight, Event Counter and PlantCare stay separate, with separate data. Event Counter already has a small "Water the plants" reminder, which suits people who want just that. PlantCare is for people who want a plan for each plant.

Later links are optional and start with the phone, not a server: sharing care days to a calendar file that any app can open, or offering a plant purchase to Spendlight through the share menu.
