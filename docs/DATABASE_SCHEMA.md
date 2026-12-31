# Database schema

SQLite through Drift. The MVP has nine tables plus a read-only species file. Later tables are listed so that nothing in the MVP blocks them, but **they are not created early**.

> **Built in 0.2.0:** `spaces`, `plants`, `care_rules`, `care_events`, `photos` and `settings`, with fewer columns than below. Tags, measurements, pot, light, growth stage, `device_id` and the species file follow when a screen uses them. Undo marks an entry as removed instead of adding a correction.

## Main decisions

| Decision | Why |
|---|---|
| There is no table for care tasks | A task is calculated from a rule and the history. Stored tasks go stale after every late watering, time-zone change or edit |
| One `care_events` table for all care | Watering, fertilising and repotting share time, plant, result and note. One table gives one history and one merge rule |
| Species data is a separate read-only file | It can be replaced with an app update without touching user data, and keeps its own licences |
| Species facts are never copied into a plant | The profile can always show "about the species" apart from "your plant" |
| No users table | Firebase Authentication handles optional accounts. SQLite holds the local garden |

## MVP

```mermaid
erDiagram
    SPACES ||--o{ SPACES : contains
    SPACES ||--o{ PLANTS : holds
    PLANTS ||--o{ CARE_RULES : has
    PLANTS ||--o{ CARE_EVENTS : has
    CARE_RULES |o--o{ CARE_EVENTS : "led to"
    PLANTS ||--o{ PHOTOS : has
    PLANTS ||--o{ PLANT_TAGS : has
    TAGS ||--o{ PLANT_TAGS : marks
    PLANTS ||--o{ MEASUREMENTS : has
    SPECIES |o..o{ PLANTS : "described by"
```

Every editable table also has `id` (UUIDv7 text, primary key), `created_at`, `updated_at` (UTC milliseconds), `device_id` and `deleted_at`.

### `spaces`
| Column | Type | Notes |
|---|---|---|
| `parent_id` | text, null | → `spaces`. At most two levels: Home › Balcony |
| `name`, `icon` | text | |
| `kind` | text | `indoor`, `covered`, `outdoor`. Decides whether rain and weather count |
| `light` | text, null | `low`, `medium`, `bright`, `direct` |
| `sort_order` | integer | Also the walking order |

### `plants`
| Column | Type | Notes |
|---|---|---|
| `space_id` | text, null | → `spaces`, set to null if the space goes |
| `name` | text | The only required field |
| `species_key` | text, null | Key into the species file. No foreign key, because that is another database |
| `scientific_name`, `common_name` | text, null | Kept as typed, so nothing is lost if species data changes |
| `category` | text, null | |
| `acquired_on` | text, null | A day, `YYYY-MM-DD` |
| `growth_stage` | text, null | `seedling`, `growing`, `mature`, `flowering`, `fruiting`, `dormant` |
| `grows_in` | text | `pot`, `hanging`, `ground`, `water`. Built in 0.2.0 |
| `pot_diameter_mm`, `pot_material`, `pot_drains` | null | The pot changes how fast soil dries |
| `cover_photo_id` | text, null | → `photos` |
| `notes` | text | |
| `status` | text | `alive`, `given_away`, `dead`. History stays |

### `care_rules`
| Column | Type | Notes |
|---|---|---|
| `plant_id` | text | → `plants`, cascade |
| `care` | text | `water`, `fertilise`, `prune`, `inspect`, `clean`, `repot`, `rotate`, `mist`, `custom` |
| `mode` | text | `weekdays`, `interval`, `check` |
| `weekdays` | integer, null | Bit mask, for `weekdays` |
| `min_days`, `ideal_days`, `max_days` | integer, null | The care window, for `interval` and `check` |
| `dryness` | text, null | Which soil state to wait for, for `check` |
| `season` | text (JSON) | Factor by month and pauses, such as no fertiliser in dormancy |
| `source` | text | `user`, `species`, `learned`. Shown to the user |
| `start_days` | real, null | Where learning begins, for `check`. What was learned is worked out from `care_events` and never stored |
| `starts_on`, `ends_on`, `paused_until` | text, null | Days |
| `label`, `is_active` | | `label` is for `custom` |

One active rule per plant and kind of care, except `custom`. Constraint: `min_days <= ideal_days <= max_days`.

### `care_events` (append-only)
| Column | Type | Notes |
|---|---|---|
| `plant_id` | text | → `plants`, cascade |
| `rule_id` | text, null | → `care_rules`. Null when done without a plan |
| `care` | text | As above |
| `action` | text | `done`, `checked_moist`, `postponed`, `skipped`, `observed`, `corrected` |
| `happened_on` | text | The day it counts for |
| `happened_at` | integer | The moment |
| `postponed_to` | text, null | |
| `soil_before` | text, null | `wet`, `moist`, `dry`, `very_dry` |
| `amount_ml`, `product`, `note` | null | |
| `origin` | text | `user`, `rain`, `sensor`, `import` |
| `corrects_id` | text, null | → `care_events` |

`observed` is water the plant received that nobody confirmed giving, such as rain or a sensor reading.

### `photos`, `measurements`, `tags`, `plant_tags`, `settings`
- `photos`: `plant_id`, `taken_on`, `path`, `thumb_path`, `width`, `height`, `sha256`, `caption`.
- `measurements`: `plant_id`, `measured_on`, `kind` (`height`, `width`, `leaves`), `value`, `unit`, `method` (`measured`, `estimated`).
- `tags`: `name`, `colour`. `plant_tags`: `plant_id`, `tag_id`.
- `settings`: `key`, `value` as JSON. Device-only keys are marked and left out of backups.

### Indexes
`plants(space_id)`, `care_rules(plant_id, is_active)`, `care_events(plant_id, care, happened_on DESC)`, `care_events(happened_on)`, `photos(plant_id, taken_on DESC)`.

## Care states

The brief names six states. Two are calculated and four are stored:

| State | Where it lives |
|---|---|
| Scheduled | Calculated from a `weekdays` or `interval` rule |
| Suggested | Calculated from a `check` rule, or changed by weather |
| Observed | `care_events.action = observed` |
| Confirmed | `done`, entered by a person |
| Postponed | `postponed`, with a new day |
| Skipped | `skipped` |

## Species file (read-only)

> **Built in 0.5.0** as `assets/species/plants.json`, read by `lib/domain/species.dart`. A plant finds its kind by its scientific name, so the user's data did not change. The tables below are for the day when the file gets too large.

| Table | Content |
|---|---|
| `species` | Key, accepted scientific name, family, native range, growth habit, sizes, lifespan |
| `species_names` | Common names by language, synonyms. Full-text index for search |
| `species_care` | Dryness class, light, humidity, temperature, feeding, dormancy, repotting |
| `species_facts` | Everything else, by section: appearance, flowering, pests, propagation |
| `sources` | Name, address, licence, author, date read |

Each fact has a `source_id`, so that the app can show where it comes from. A missing fact is empty and shown as "not known". It is never guessed.

## Later

| Phase | Tables | Attaches to |
|---|---|---|
| 3 | `observations` (symptoms, severity, possible causes, model and version, resolved on), `weather_days`, `supplies` | `plants`, `spaces` |
| 4 | `space_maps` (size, outline, background picture), `placements` (x, y, z, rotation in metres), `plant_embeddings` (vector, model, photo) | `spaces`, `plants`, `photos` |
| 4 | `spatial_anchors` (platform, opaque data, expiry). Device-only, never synced | `placements` |
| 5 | `sensors`, `sensor_readings` (trimmed to daily values) | `plants`, `spaces` |
| Sync | `households`, `members`, `outbox` | All |

Placements use metres from one corner of the space in the 2D version already. Then 3D only adds a height, and nothing has to be converted.

## Migrations

1. Change the tables, raise `schemaVersion`, add one step per version.
2. Run Drift's `make-migrations` to keep a copy of the layout and create tests.
3. Test the upgrade from every published version with sample data.
4. The app copies the database file before an upgrade and keeps the copy until the next successful start.
5. If an upgrade fails, the app shows a recovery page with "Export my data". It never starts with an empty database.
6. A published layout is never edited. Columns are added, not reused with another meaning.
