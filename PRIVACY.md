# Privacy

PlantCare works without an account and has no ads or tracking. Your plants, photos and notes are stored on your phone.

**Photos** are copied into the app without the place and other hidden data they hold.

**Milestones** are saved in your plant notes. They are included with notes in backups, exports and optional garden sync.

**Backups and exports** go only where you save them. A backup is encrypted with your password. An export is not.

**Android's own backup** is turned off, so no copy goes to Google by itself.

## Account and garden sync

On Android, you can sign in under Settings with Google or with an email address and password. Firebase Authentication handles the sign-in. PlantCare uploads your garden when you turn on sync.

Firestore stores the account name and email when available, along with spaces, plants, care rules, care history, garden preferences and small copies of plant photos. Other devices signed in to your account can restore this data. Device settings such as notifications and update preferences stay on that phone.

Signing out stops syncing on the phone and keeps the local garden. Deleting your account from the Account page removes the Firebase account and the garden stored online. The deletion leaves an account identifier and timestamp in Firestore to block writes from devices with an older session. The garden on your phone stays until you delete it from the device.

## Updates, only if you want them

PlantCare only checks for updates after you allow automatic checks or press *Look now*.

It then asks GitHub for the list of versions, at most once a day, and downloads a new one when you press *Update*. It sends nothing about you or your plants. GitHub sees your internet address, as with every page you open. You can turn this off under Settings, Updates.

## Permissions

| Permission | For |
|---|---|
| Notifications | The daily reminder, if you want one. It is planned and shown by your phone, without the internet |
| Start with the phone | Planning the reminder again after a restart |
| Internet | Optional updates, sign-in and garden sync |
| Network status | Firebase checks whether the device can connect |
| Biometric and fingerprint | Android's credential library can use the device's screen unlock during sign-in |
| Google services settings | Firebase Authentication's reCAPTCHA library declares access to Google services configuration |
| Install apps | Updates of PlantCare itself. You allow this in the settings of your phone, and Android asks again each time |

PlantCare does not ask for your camera or your photos. Android's own camera and photo picker hand over only the picture you choose.
