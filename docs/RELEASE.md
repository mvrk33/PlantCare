# Making a release

PlantCare is only released on GitHub. Installed apps read these releases, so the names below are a promise to every version that is out there. **Never change them.**

| What | How it has to be |
|---|---|
| Tag | `v0.3.0`, the same as in `pubspec.yaml` and `lib/domain/about.dart` |
| Files | `plantcare-arm64-0.3.0.apk`, `plantcare-arm32-0.3.0.apk`, `plantcare-x86_64-0.3.0.apk`, built with `--split-per-abi` |
| Kind | A normal release. Apps leave out drafts and pre-releases |
| Notes | What is new. The app shows them as plain words |

## Steps

1. Raise the version and the number behind the `+` in `pubspec.yaml`, and `appVersion`. The number has to grow and stay below 1000. Add to `CHANGELOG.md`.
2. Run the checks of [CONTRIBUTING.md](../CONTRIBUTING.md), push, and wait for GitHub's.
3. Build: `flutter build apk --release --split-per-abi --android-project-arg=publicRelease=true`. It stops without the release key.
4. Check the signature of each file. The SHA-256 has to be `cd0b948fd48b5a327748c2943ba090c510bf41cdfc99b3f56424361610199acc`.
5. On an emulator, install the last release, add plants, and install the new one over it. All plants must be there.
6. Rename the files as above, add `SHA256SUMS.txt`, and create the release **as a draft**. Apps see it the moment it is public, so it has to be whole before. Then publish it.
7. **Tell the apps**, each time, also after taking a release back:

```
python tool/update_list.py build/updates.json
gh release upload updates build/updates.json --clobber
python tool/update_list.py --check
```

Apps read this list first. GitHub's own answers only 60 questions an hour from one address, which a whole mobile network can share.

## Android cloud setup

For a release with sync, download the Android configuration for `io.github.mvrk33.plantcare` into `android/app/google-services.json`. Register the signing certificate for each build that will use Google sign-in. Enable Google and Email/Password in Firebase Authentication. Deploy the rules and indexes in `firebase/` to the same project before publishing.

Builds without this configuration, including the separate `checkApp` update-testing build, run with the local garden and file backups.

## Trying updates out

A copy with a name of its own can be updated from this computer:

```
flutter build apk --release --split-per-abi --android-project-arg=checkApp=true --dart-define=UPDATES=http://10.0.2.2:8123/updates.json
```

Build a second one with `--build-name 9.0.0 --build-number 900`, serve it with a list in the shape of `updates.json`, and press *Look now*. A version that cannot update itself cannot be repaired by an update, so do this whenever something about updates changed.

## If the key is lost

Nobody can update any more. Everybody has to make a backup, uninstall the app, install one with a new key, and restore. Keep copies of the key and its password in two other places.
