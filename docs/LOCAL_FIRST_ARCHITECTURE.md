# Local-first architecture

The phone holds the data. Everything needed to look after plants works in flight mode, without an account, for as long as the app is installed.

## Rules

1. Garden screens read from the local database and work without the network.
2. Account screens show network activity and errors while the garden remains available.
3. Nothing leaves the phone before the user has turned that feature on, and the switch says what is sent and to whom.
4. A failed migration never deletes or replaces a database.
5. Any export can be read without PlantCare.

```mermaid
flowchart LR
    UI[Screens] --> ST[Riverpod providers]
    ST --> DB[(Local SQLite)]
    ST --> FS[Photo files]
    SP[(Bundled species data<br/>read-only)] --> ST
    DB --> EN[Scheduling engine] --> ST
    EN --> NO[Local reminders]
    DB <--> BK[Encrypted backup file]
    DB <-. account opt-in .-> SY[Firestore garden sync]
    BK -. chosen by the user .-> DR[Files, WebDAV or Drive]
    WE[Weather] -. opt-in .-> CA[(Local cache)] --> EN
    AI[Photo identification] -. one photo at a time .-> ST
```

## What works where

| Feature | Offline | Leaves the phone |
|---|---|---|
| Plants, spaces, notes, photos | Always | Records and small photos when sync is on |
| Care plan, calendar, history, reminders | Always | Care history and garden preferences when sync is on |
| Bundled species profiles and search | Always | Nothing |
| Export and backup to a file | Always | Only where the user saves it |
| Weather | Uses the last forecast, marked with its age, and ignores it once too old | Rounded coordinates |
| Photo identification | No | The chosen photo, stripped of location data |
| Photo health check | On-device version only if one proves good enough | The chosen photo, if a cloud service is used |
| Sync | Changes wait in the local database | Garden records and small photos in the signed-in Firestore account |

## Local storage

| Option | State in December 2026 | Verdict |
|---|---|---|
| **Drift on SQLite** | [2.36.0, three weeks old, MIT](https://pub.dev/packages/drift). Typed queries, tested migrations | **Use.** Already used in Spendlight |
| ObjectBox | [5.3.2](https://pub.dev/packages/objectbox). Native library has separate terms | No |
| Isar | [Last stable release three years ago](https://pub.dev/packages/isar) | No |
| Hive | [Last stable release about four years ago](https://pub.dev/packages/hive) | No. Event Counter uses it, so do not copy that part |

**Photos** are files, not database blobs: a display copy of at most 2048 px on the long side and a thumbnail, named by photo ID. Location data is removed on import. The database holds the relative path, size and SHA-256. A clean-up job removes files without a row only after they are 30 days old.

**Encryption.** The live database and photos rely on the phone's app sandbox and device encryption. Backups are always encrypted unless the user picks a plain export. Encrypting the live database, as Spendlight does, adds a key that can be lost along with all data, and would protect little while photos stay as normal files. If this is wanted later, Drift [recommends SQLite3 Multiple Ciphers](https://drift.simonbinder.eu/platforms/encryption/). Android's automatic Google backup is turned off, so that no copy leaves the phone unasked.

## Backup and restore (MVP)

- One `.plantcare` file with the data as JSON and the photos, encrypted with XChaCha20-Poly1305. The key comes from the password through Argon2id (64 MiB, 3 passes). It is written and read in pieces of 1 MiB, so photos may be larger than the memory. Pieces cannot be changed, swapped, left out or cut off without notice. The layout stands in `lib/data/backup/sealed_file.dart` and `backups.dart`.
- Saved and opened through the system file picker. This already reaches Drive, iCloud Drive and similar without any of their code in the app.
- Restore checks the whole file in a temporary folder, tries the data in a database of its own, shows what is inside, then swaps in one step. The previous data is kept for 30 days.
- The app reminds the user when the last backup is old and much has changed. This can be turned off.
- **Plain export:** ZIP with CSV for plants, spaces and care history, plus photos. Documented and versioned.

## Garden sync on Android

File backups restore a snapshot. Optional account sync merges individual garden records across phones. Firestore holds the small photo copies and the local originals stay in the app's photo folder. A phone receiving a photo from Firestore displays the small copy.

Each device keeps the last synced version of the records. It uses that version to distinguish its current changes from changes made elsewhere. People sign in to their own garden, and Firestore rules restrict reads and writes to the account that owns it.

## Built in from day one, so sync stays possible

- UUIDv7 primary keys made on the phone.
- Garden rows track `updated_at` and support a deletion marker.
- Care history is append-only. A correction is a new entry that points at the old one.
- Plans are calculated and never stored as facts, so they can never conflict.
- Dates that belong to a day are stored as a day, not a moment. Travel must not move a watering.

## Conflict rules

| Data | Rule | Why |
|---|---|---|
| Care events | Keep distinct event IDs and sync corrections to the same ID | Both recorded events are available |
| Plants, spaces and rules | Keep the latest version of the record when both phones edit it | A change to one plant leaves the others alone |
| Deleted records | Sync deletion markers and keep versions for phones that reconnect later | Older copies cannot bring back a newer deletion |
| Photos | Keep photos with distinct IDs and upload the thumbnail | The garden can restore within a small download |

When both phones change the same record before seeing the other's change, edit times can be affected by the phones' clocks. A phone that has already synced a record can make a newer version even when its clock is slow.

## Reminders

Reminders must work with no server, within the limits of both systems.

| Limit | Consequence |
|---|---|
| iOS allows [64 pending reminders](https://developer.apple.com/forums/thread/811171), without exception | One reminder per care round, not per plant |
| Android [exact alarms](https://support.google.com/googleplay/android-developer/answer/16558241?hl=en) are for alarm and calendar apps | Use inexact alarms. They [normally arrive within the hour](https://developer.android.com/develop/background-work/services/alarms), which is fine for plants |
| Android 13 and later needs [permission](https://developer.android.com/develop/ui/views/notifications/notification-permission) | Ask after the first plant is saved, with the reason |
| Some phone makers [stop background apps](https://dontkillmyapp.com/) | A "Do reminders work?" test in Settings, with steps for that brand |
| Background jobs run when the system likes | Never depend on them for a reminder |

The app plans 14 days ahead, as if nobody did anything until then, and one last reminder after that which asks to open the app. Otherwise a phone would fall silent without a word. It plans anew after every change. Android keeps the list in a small file and sets an alarm for the next one only. After a restart, an update, or a change of time, Android sets it again without the app.

## Tests this design must pass

- Every MVP flow in flight mode, from a fresh install.
- Upgrade from every published database version, with data.
- Power loss during restore, simulated by stopping at every step.
- Backup from Android restored on iOS, and the reverse.
- A damaged, cut or wrong-password backup changes nothing.
- 500 plants, 20,000 care events and 5,000 photos stay smooth.
