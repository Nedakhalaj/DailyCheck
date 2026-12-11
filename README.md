# DailyCheck

A daily check-in app for people who live alone.

Tap "I'm okay" once a day. If you miss your deadline, the people you chose get an email.

<p>
  <img src="docs/images/main-light.png" width="250" alt="Main screen, light mode">
  <img src="docs/images/main-dark.png" width="250" alt="Main screen, dark mode">
</p>

**Status:** in development. Next steps: app icon, tests, TestFlight.

## Why

Many people live alone. If something happens to them, it can take days before anyone notices. DailyCheck gives them a simple safety net: one tap a day, and the people they trust are told if the tap does not come.

## Features

- One big "I'm okay" button, with a clear "Done for today" state
- A daily deadline that the user chooses
- Up to 3 contacts who get an email if the deadline is missed
- A follow-up email after 24 hours if there is still no check-in (2 emails maximum)
- A reminder notification on the phone 1 hour before the deadline
- First-launch setup: name, one contact and a deadline
- A warning on the main screen when there are no contacts
- "Delete my data" in Settings, and automatic deletion of inactive data after 30 days
- No account and no password: anonymous sign-in
- Light and dark mode

## How it works

```mermaid
flowchart LR
    A[iPhone app] -- check-in, deadline, contacts --> B[(Firestore)]
    C[Cloud Scheduler<br>every 15 minutes] --> D[Cloud Function]
    D -- finds missed deadlines --> B
    D -- alert email --> E[Resend]
    E --> F[Contacts]
```

1. The app saves the last check-in and the next deadline in Firestore.
2. Every 15 minutes, a Cloud Function looks for users whose deadline has passed.
3. For each one, it sends one email per contact through Resend.
4. After 24 hours, it sends one follow-up email if there is still no check-in.
5. If the user never checks in again, their data is deleted 30 days after the follow-up.

A missed check-in is "nothing happening", and nothing happening cannot call an API. That is why a clock starts the function instead of the app.

## Tech stack

| Part | Technology |
|---|---|
| iOS app | Swift, SwiftUI, MVVM with `@Observable` |
| Local storage | UserDefaults |
| Notifications | UserNotifications (local reminders) |
| Sign-in | Firebase Authentication (anonymous) |
| Database | Cloud Firestore (europe-north1, Finland) |
| Backend | Cloud Functions for Firebase v2, Node.js 24 (europe-west1, Belgium) |
| Email | Resend, sent from a verified domain |
| CI/CD | GitHub Actions |

## Architecture

```text
DailyCheck/
├── DailyCheckApp.swift            App entry, Firebase setup
├── Views/
│   ├── ContentView.swift          Main screen
│   ├── SetupView.swift            First-launch setup
│   └── SettingsView.swift         Name, deadline, contacts, delete data
├── ViewModels/
│   └── CheckInViewModel.swift     State and app rules
└── Services/
    ├── AuthService.swift          Anonymous sign-in
    ├── FirestoreService.swift     Reads and writes Firestore
    └── NotificationManager.swift  Local reminders
functions/
└── index.js                       Scheduled function: alerts, follow-ups, auto-delete
```

- **Views** only show state and pass taps on.
- **The ViewModel** holds the state and the rules, for example `hasCheckedInToday` and `needsSetup`.
- **Services** talk to Firebase and iOS. Views never call them directly.

## Privacy

- No analytics, no ads and no tracking.
- User data is stored in the EU (Firestore in Finland).
- Users can delete all their data from Settings.
- Inactive data is deleted automatically.
- Security rules only let each user read and write their own document.

Full policy: [Privacy policy](https://nedakhalaj.github.io/DailyCheck/privacy.html)

## CI/CD

- **Check functions:** runs `node --check` on `functions/index.js` for every pull request and every push to `main`.
- **Deploy functions:** deploys the Cloud Function automatically when `functions/` changes on `main`. It logs in with a Google service account that only has the roles it needs.

## Run it yourself

You need Xcode 27, Node.js 24, the Firebase CLI and your own Firebase project on the Blaze plan.

1. Clone the repo.
2. Create a Firebase project and add an iOS app with your own bundle ID.
3. Download `GoogleService-Info.plist` and put it in the `DailyCheck/` folder. It is not in the repo on purpose.
4. Turn on Anonymous sign-in and create a Firestore database.
5. Create a Resend account and save the API key as a secret:

   ```bash
   firebase functions:secrets:set RESEND_API_KEY
   ```

6. Install and deploy the function:

   ```bash
   cd functions
   npm install
   cd ..
   firebase deploy --only functions
   ```

7. Open `DailyCheck.xcodeproj` and run the app.

## Roadmap

- [ ] App icon
- [ ] Unit tests for the ViewModel
- [ ] iOS build and tests in CI
- [ ] TestFlight
- [ ] App Store release

## About

Designed and built by Neda Khalaj as a portfolio project during the Mobile Application Developer (iOS) program at Folkuniversitetet.

The app will be published through Royan AB.
