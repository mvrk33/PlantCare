# iOS development without a Mac

> **Decided on 31 December 2026: iOS is skipped for now.** The project is Android only, with no iOS folder and no iOS checks. This page is kept for the day that changes. `flutter create --platforms ios .` adds the iOS project.

Researched 31 December 2026. Prices and rules change, so check the linked page before paying for anything.

## Summary

- Building, signing, uploading and screenshots can all run on hosted macOS. No Mac has to be bought.
- **Enrolment comes first, and needs an Apple device.** From India, the Apple Developer Program can only be joined [through the Apple Developer app](https://developer.apple.com/support/enrollment/), on [an iPhone, iPad or qualifying Mac](https://developer.apple.com/support/app-account/), and the same device must be used throughout.
- Android is released first. iOS is compiled and tested in CI from the first week, so it never falls behind, but the Apple fee waits until the Android app is stable.

## What needs what

| Work | Windows PC | Hosted macOS | Real iPhone |
|---|---|---|---|
| Dart code, database, scheduling, most UI | Yes | | |
| Unit, widget and golden tests | Yes | | |
| Android build, emulator, device | Yes | | |
| iOS compile check | No | Yes | |
| iOS simulator tests and screenshots | No | Yes | |
| Signing and TestFlight upload | Prepare keys only | Yes | |
| Joining the Apple Developer Program from India | No | No | Yes, or an iPad |
| Camera quality, AR, battery | No | No | Yes |
| Whether reminders really arrive | No | Partly | Yes |
| Home screen widget layout | No | Yes, a rented interactive Mac helps | Final check |

A local iOS build on Windows is not possible. A green simulator test does not prove that the camera, AR or notification delivery works.

## Services compared

| Service | Cost found | Use |
|---|---|---|
| GitHub Actions | [Free for public repositories on standard runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), including macOS on M1. [5 macOS jobs at once, 6 hours each](https://docs.github.com/en/actions/reference/limits) | **Main choice.** The [macOS 26 image](https://raw.githubusercontent.com/actions/runner-images/main/images/macos/macos-26-arm64-Readme.md) has Xcode 26.6 and simulators |
| Codemagic | [250 free minutes a month, then $0.095 a minute](https://codemagic.io/pricing/) | **Signing helper.** Can [create the certificate from an API key](https://docs.codemagic.io/yaml-code-signing/signing-ios/) in its web page |
| Expo EAS | [15 iOS builds free](https://expo.dev/pricing) | Not for Flutter |
| Firebase Test Lab | [Supports iOS XCTest](https://firebase.google.com/docs/test-lab/ios/get-started). Whether the free quota covers iOS was not confirmed | Later, for crashes on real models |
| BrowserStack | The [open-source programme](https://www.browserstack.com/open-source) does not name App Live, which is the part needed | Only if no iPhone can be borrowed |
| Rented Mac | About €0.22 an hour with a 24-hour minimum at [Scaleway](https://scaleway.com/en/pricing/apple-silicon) (price seen in search results only) | One or two days for widgets or Xcode debugging |

## Plan

1. **From the first commit.** CI runs `flutter build ios --release --no-codesign` on `macos-latest`. Spendlight already does this. Keep it in its own workflow, so that a wait for a free Mac does not mark good work as failed.
2. **With the MVP.** Add simulator integration tests for the main flows, plus screenshots in light, dark and large text.
3. **When Android is stable.** Borrow or buy a used iPhone that can run the current iOS. Install the Apple Developer app and enrol. The fee is [99 USD a year, shown in local currency](https://developer.apple.com/programs/enroll/). A current official rupee price was not found.
4. **Sign.** Create an App Store Connect API key. Let Codemagic create the certificate, or import a `.p12` and profile into [GitHub secrets](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications). Keep them in a protected environment that pull requests cannot reach.
5. **TestFlight.** [100 internal and 10,000 external testers](https://developer.apple.com/testflight/). The first external build is reviewed, and [builds last 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview).
6. **App Store.** Submit after the device checklist below passes.

Before enrolment, an unsigned build can be put on your own iPhone from Windows with a free Apple Account. It is limited to [3 apps per device and 7 days](https://developer.apple.com/support/compare-memberships/). The usual tool, [Sideloadly](https://sideloadly.io/), is third-party, so use a spare Apple Account.

## App Store requirements

- [Xcode 26 or later with the iOS 26 SDK](https://developer.apple.com/news/upcoming-requirements/), updated age-rating answers and required-reason API declarations.
- Flutter and `flutter_local_notifications` are on Apple's list of [SDKs that need a privacy manifest](https://developer.apple.com/support/third-party-SDK-requirements/). Check that the shipped versions contain one.
- [In-app account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app/) applies only to apps that create accounts. The MVP has none.
- Purpose texts are needed for camera, photos and, later, location.

## Device checklist before release

- Reminders arrive with the app closed, after a restart and after a time-zone change.
- There are never more than 64 pending reminders.
- Camera, photo picker and denied permissions all work.
- Backup and restore work through the Files app, including a backup made on Android.
- VoiceOver can complete "add a plant" and "finish today's round".
- Largest text size, dark mode and the smallest supported iPhone all look right.

## Risks

| Risk | What to do |
|---|---|
| Enrolment fails. Developers in 2026 reported "not available in your region" at payment, without an answer ([July](https://developer.apple.com/forums/thread/836869), [November](https://developer.apple.com/forums/thread/858258)) | Try enrolment before promising an iOS date. Contact Apple support early |
| Fee each year for a free app | Release on Android first and decide with real demand |
| Problems that only appear on devices | Do not call iOS supported until the checklist has passed on a real iPhone |
| Certificate or key is lost | Keep an encrypted offline copy of the key and the renewal date |
