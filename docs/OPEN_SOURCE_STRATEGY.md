# Open-source strategy

## Licence

**Keep MIT**, which the repository already has. This is a technical summary, not legal advice.

| Licence | Advantage | Disadvantage | App Store |
|---|---|---|---|
| **MIT** | Short, known, same as the sibling apps | Anyone may close a copy. No express patent grant | No known conflict |
| Apache-2.0 | Adds a patent grant | More to follow, little gain for this app | No known conflict |
| MPL-2.0 | Changed files stay open | Less familiar to contributors | [FAQ does not cover it](https://www.mozilla.org/en-US/MPL/2.0/FAQ/) |
| GPL-3.0 | Copies must stay open | The [FSF argues](https://www.fsf.org/blogs/licensing/more-about-the-app-store-gpl-enforcement) that App Store terms conflict with the GPL | Risky, also with outside contributors |

MIT covers the code only. Species data, pictures, fonts, icons and AI models keep their own licences.

## Tracking other people's work

`THIRD_PARTY.md` lists every item that is not a normal pub package, before it is merged:

| Column | Example |
|---|---|
| Item and version | Name, version or commit |
| Kind | Code, data, picture, font, **model code**, **model weights**, **training data** |
| Licence, with link | SPDX name |
| Commercial use | Yes, no, unclear |
| Attribution needed | Exact text and where the app shows it |
| Date checked | |

Rules:
- "Non-commercial", "research only" and "unclear" are not allowed in the app or its data.
- A model needs three answers: code, weights and training data.
- ShareAlike data stays in its own file with its own notice.
- GPL code does not go into the app binary.
- The app shows sources on each plant profile, and all licences under Settings.

## Repository

```
lib/            App, in the layers described in ARCHITECTURE.md
test/           Unit, widget, architecture and migration tests
integration_test/
assets/species/ Bundled species file and its notices
tool/           Scripts, including the species data builder
docs/           These documents, and decisions/ for later ones
.github/        Workflows, templates, dependabot
```

To add with the first code: `README.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `PRIVACY.md`, `CHANGELOG.md`, `THIRD_PARTY.md`.

**Issue forms:** problem, idea, and *plant data correction*. The last one asks for species, wrong value, right value and source. It is the easiest way for people who do not code to help.

**Pull request template:** what changed, how it was tested, screenshots in light and dark, whether the database layout changes, whether anything new leaves the phone, and new third-party items.

**Contributions** are accepted under MIT, without a contributor agreement. Large changes start with an issue.

## Checks in CI

| Check | When | Blocks merging |
|---|---|---|
| `dart format`, `dart analyze --fatal-infos` | Every pull request | Yes |
| Unit, widget, architecture and migration tests, split into parallel jobs | Every pull request | Yes |
| Android release build | Every pull request | Yes |
| Licence list with [`very_good packages check licenses`](https://pub.dev/packages/very_good_cli) | Every pull request | Yes |
| [OSV-Scanner](https://google.github.io/osv-scanner/supported-languages-and-lockfiles/) on `pubspec.lock` | Pull requests and weekly | Yes, when a fix exists |
| [CodeQL](https://codeql.github.com/docs/codeql-overview/supported-languages-and-frameworks/) for workflows and Kotlin. It does not support Dart | Weekly | No |

## Security

- [Pin actions to full commit IDs](https://docs.github.com/en/actions/reference/security/secure-use), use read-only tokens, and avoid `pull_request_target`.
- Dependabot for pub packages and actions, grouped weekly.
- Signing keys sit in a protected environment that only release tags can reach.
- No service keys in the code. A key inside an app can always be taken out, so a paid service needs the user's own key or a small relay.
- `SECURITY.md` points to GitHub's private reporting.
- A new package needs a reason, a recent release, a known licence and a look at what it pulls in.

## Releases

1. Semantic versions, a changelog written for users, and a signed tag.
2. The APK is built on the maintainer's computer, because the release key is not on GitHub: `flutter build apk --release --android-project-arg=publicRelease=true`. It stops if the key is missing.
3. The signature must show this SHA-256 fingerprint: `cd0b948fd48b5a327748c2943ba090c510bf41cdfc99b3f56424361610199acc`. APKs are attached with their SHA-256 sums.
4. A test build with its own application ID can be installed next to the real one, as in Spendlight.

| Channel | Order | What it needs |
|---|---|---|
| GitHub Releases | 1 | Nothing more |
| Google Play | 2 | [25 USD once](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en). A personal account created after 13 November 2023 needs a [closed test with 12 people for 14 days](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en). Target [API 36](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en) |
| F-Droid | 3 | [No Google Play Services or Firebase](https://f-droid.org/docs/Inclusion_Policy/) in that build |
| TestFlight, App Store | Skipped for now | See [IOS_DEVELOPMENT.md](IOS_DEVELOPMENT.md) |

The default build contains no Google libraries. If Drive backup is added, it lives in a separate Play flavour.

**Watch:** Android [developer verification](https://developer.android.com/developer-verification/guides) began in four countries in September 2026 and is planned to go global in 2027. No date for India was found. Register the package name and signing keys with a Play Console account before then, including the key F-Droid would use.
