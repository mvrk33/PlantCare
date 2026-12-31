# UI and UX

The layout below comes from user reviews and the features of other apps in [COMPETITOR_RESEARCH.md](COMPETITOR_RESEARCH.md). Competing apps were not installed and compared screen by screen. Nothing here has been tested with users yet.

## Navigation

The brief suggests five tabs: Home, My Plants, Spaces, Care Calendar, Discover. **Recommended at first: three tabs and one button.** What was built is noted below.

| Tab | Holds | Why |
|---|---|---|
| **Today** | The round, what comes next, calendar button | Most visits are for this |
| **Plants** | All plants, shown by space or as a list, with search and filters | Plants and Spaces are two views of the same thing |
| **Journal** | Past care and photos of all plants | History is what people value most |
| **+** | Add plant, enter care, add photo | |

The calendar opens from Today, because it answers "what comes next". Settings sit behind an icon. Discover is dropped: it would need constant new content. Species search is part of adding a plant. In the MVP, Journal shows the care history. Maps later become a third view in Plants.

```mermaid
flowchart TD
    T[Today] --> R[Round] --> A[Answer: Wet, Damp, Dry, Watered]
    T --> C[Calendar] --> D[Day]
    P[Plants] --> S[Space] --> PL[Plant]
    P --> PL
    PL --> RU[Care rule] & SP[About this species] & PH[Photos] & H[History]
    J[Journal] --> H2[Entry] --> PL
    PLUS[+] --> N[New plant] --> PL
    PLUS --> Q[Enter care]
    T --> SE[Settings] --> B[Backup] & RE[Reminders] & W[My days]
```

> **Built in 0.2.0:** four tabs and a plus: Today, Plants, Spaces, Settings. Spaces got a tab of its own, as the bar has room for it. The answers are **Still moist** and **Dry, watered**, because "Dry" alone did not say whether the plant got water. The calendar came in 0.4.0, opened from Today. A page for the journal follows.

## Screens

| Screen | Purpose | Empty state |
|---|---|---|
| Welcome | One page: what it does, data stays here. Add plant, or restore | |
| Today | Today's round and the next one | "All plants are fine until Thursday" |
| Round | Work through plants room by room | |
| Calendar | Month with rounds, day below | "Your plan appears with the first plant" |
| Plants | Pictures by space, or a list | "Add your first plant. A name is enough" |
| Space | Its plants, light, next care | "No plants here yet" |
| Plant | See below | |
| New or edit plant | Name first, the rest folded away | |
| Species search | Offline search | "Not in our list. Use the name anyway" |
| Care rule | Kind of rule, window, months, why | |
| Journal | Care and photos by day | "What you do today will appear here" |
| Settings, My days, Reminders, Backup, Sources | | |

## Wireframes

**Today**
```
┌──────────────────────────────┐
│ Thursday                 ⚙  │
│ 6 plants, about 8 minutes    │
│ ┌──────────────────────────┐ │
│ │ Balcony          4       │ │
│ │ (o)(o)(o)(o)             │ │
│ │ Living room      2       │ │
│ │ (o)(o)                   │ │
│ │      [ Start round ]     │ │
│ └──────────────────────────┘ │
│ Every day: Seedlings  [✓]    │
│                              │
│ Next: Sunday, 5 plants    ▸  │
├──────────────────────────────┤
│  Today    Plants    Journal  │
└──────────────────────────────┘
```

**Round**, one room at a time
```
│ Balcony            2 of 4    │
│ (o) Tulsi                    │
│     Usually dry after 2 days │
│     How is the soil?         │
│     [ Wet ] [ Damp ] [ Dry ] │
│ (o) Hibiscus  + feed today   │
│     One day early, you are   │
│     here anyway              │
│     [ Wet ] [ Damp ] [ Dry ] │
│ [ All watered here except… ] │
```
"Dry" means dry and now watered. The button says so the first times. Holding a plant offers Postpone, Skip and "Watered earlier".

**Plant**
```
│ [ photo                    ] │
│ Tulsi            Balcony     │
│ Next check: Saturday      ▸  │
│ Usually dry after 2 days     │
│ [ Watered ]  [ + ]           │
│ ── Your plant ─────────────  │
│ Last care · Photos · Notes   │
│ ── About Ocimum tenuiflorum  │
│ Light · Water · Soil · …     │
│ Sources (3)                  │
```

## Main flows

1. **First plant:** Welcome → name → space → optional species and photo → saved, with the first check day. Reminder permission is asked here, with the reason.
2. **Daily round:** Reminder → Today → Start → answer per plant or room → "Done. Next round on Sunday". Undo stays available.
3. **Many plants:** After saving, "Add another here" keeps the space.
4. **Change the plan:** Plant → next check → "Why?" → change the rule or the day.
5. **New phone:** Welcome → Restore → pick file → password → preview → done.

## Design system

PlantCare belongs to the same family as **Event Counter** and follows its Classic look, in green. `lib/ui/theme.dart` holds the exact colours, and `test/theme_test.dart` checks that words on them can be read.

| Part | Rule |
|---|---|
| Large picture | One number, white on green, over a drawn garden. It goes up to the edge of the screen on Today, and is a card on the page of a plant |
| Page | Warm ground. On Today it lies over the picture with round corners |
| Cards | Corners of 24, with a solid soft edge below. A line instead in the dark |
| Bar | Floats, with 3D pictures and the plus in the middle. Pages go on behind it, so they end with `roomBelow` |
| Buttons and choices | Corners of 18, at least 48 high. What is chosen is filled |
| Pictures | [Fluent Emoji](https://github.com/microsoft/fluentui-emoji), MIT. The name of a plant decides, until there is a photo |
| Font | Poppins, bundled, SIL Open Font Licence. It has Latin and Devanagari letters. Other scripts use the font of the phone |
| Sizes | 92 for the number, 28 page, 20 section, 16 names, 15 text, 13.5 quiet |
| Colours | Green can be pressed or is chosen. Blue only means water. Red only means a problem, never "you are late" |
| Movement | 150 to 250 ms. Only fading when the phone asks for less movement |

### Components

- **Basic:** button, chip, card, sheet, field, picture, banner with undo.
- **Plant:** plant picture with state, plant row, plant card, space header, care reason line.
- **Care:** soil answer (three buttons), round section, next round card, calendar day, window bar showing earliest, ideal and latest.
- **Pages:** hero page, list page, form page, empty state.

## States

| State | Rule |
|---|---|
| Loading | Local data needs no spinner. After 300 ms, quiet placeholders |
| Error | What happened, what is safe, what to do: "The backup could not be opened. Nothing on this phone was changed. Check the password." |
| Offline | Not mentioned, except where an online feature is used |
| Saved | A short banner with Undo |
| Late | "Waiting since Monday", without red and without blame |

## Accessibility

- A round can be completed with a screen reader: "Tulsi, balcony, soil check due. Wet, damp, dry."
- Everything works at 200% text. The three soil buttons then stand below each other.
- No action needs a swipe or a long press alone.
- Photos can have a description, otherwise the plant's name is read.

## Wording

Short, friendly and concrete. "Check 4 plants", not "4 tasks overdue". "Possible cause", never "Diagnosis". "Estimated" wherever a value was not measured or reviewed.

## Reminders

A reminder is a message from one of the plants, with its photo. `lib/domain/plant_voice.dart` holds the words, and a test checks these rules:

- **Never claim to know.** The app cannot see the soil, so a plant asks for a look and never says that it is thirsty.
- **Never blame.** Nobody is late, sad or forgotten. After two days without an answer the words get calmer, not louder. Finch is [praised for this](https://www.engadget.com/apps/this-self-care-virtual-pet-is-helping-me-get-my-act-together-160027169.html).
- **Never the same twice in a row.** Words change daily and plants take turns. Duolingo found that people [tire of reminders they saw recently](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/).
- **One a day at most.** Too many is what [people dislike even in apps they love](https://slate.com/technology/2026/09/finch-app-self-care-wellness-review.html).
- **Show who speaks**, as in a chat, which is what Android [recommends the large picture for](https://developer.android.com/design/ui/mobile/guides/home-screen/notifications).

**The card** follows the one of Event Counter and is drawn in `CareCard.kt`: the garden of the Today page, the plant on the hill or its photo in a white frame, large white words, and the faces of up to four others. From Android 12 on it lies in a frame that Android draws, 48 dp high when folded. Large text takes the place of the plant. Who prefers plain reminders gets an ordinary one.

"In 3 hours" brings the same reminder back once more that day. There is no button that says "watered", because the soil should be looked at first.

## To test before building everything

Show clickable drawings to 5 people, two of them with more than 15 plants:
1. Can they finish a round without help?
2. Do they understand why a plant is one day early?
3. Do they miss a Spaces tab?
4. Is "Dry" understood as "dry and watered"?
