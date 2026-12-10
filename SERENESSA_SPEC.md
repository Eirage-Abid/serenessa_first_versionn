# Serenessa v2 — Product & Engineering Spec

Dec 9, 2026 · @Eirage

Serenessa v2 turns a half-wired prototype into a production women's safety app. The SOS has to send by itself, safe zones have to work in the background, and every button has to do what it says. This spec covers the repo `Eirage-Abid/serenessa_first_versionn` (Flutter + Firebase, last commit 24 Sep 2025) and is written to be handed to Claude Code one phase at a time.

## How to use this spec

- Work phase by phase (see Roadmap). Phase 0 must land before anything else, because several current bugs break the features built on top of them.
- Every item has an ID (`P0-3`, `IMP-SOS-2`, `NEW-7`). Reference the ID in the commit message and PR title.
- Each item lists acceptance criteria. An item is done only when every criterion passes on a real Android device, and on iOS where noted.
- When this spec and the code disagree, the code shows what exists and this spec shows what should exist.
- Items marked **Decision** need Maaz's answer before Claude Code builds them (see Open decisions).

## Goals of v2

1. **Reliable emergency response.** One action (button, shake or power-button presses) alerts every trusted contact with a live location link within 10 seconds, with or without internet, and without the user pressing Send.
2. **Passive protection.** Safe zones, check-in timers and journey tracking watch over the user in the background, so she does not have to open the app at the right moment.
3. **Production quality.** Clean architecture, one data model, secured Firebase, tests on the emergency paths, and a build that passes Play Store and App Store review.

## Free-tier constraint

v2 runs at zero cost: the Firebase project stays on the no-cost Spark plan with no card attached, and no paid API is called. Two Firebase products need the paid Blaze plan even when usage would stay inside the free quota, so v2 does without them.

| Needs Blaze or billing | Used for | Free replacement in v2 |
| --- | --- | --- |
| Cloud Functions | Sending push alerts, scheduled jobs | A small relay on the Cloudflare Workers free plan holds the FCM credentials and sends pushes. The app calls it with the user's Firebase ID token, which the relay verifies. Scheduled jobs run there as cron triggers |
| Cloud Storage for Firebase | Profile photos, evidence recordings | Profile photo: compressed to about 256 px and 30 KB, stored as base64 in the user document (Firestore's limit is 1 MiB per document). Evidence capture is deferred |
| Paid SMS or WhatsApp provider | Alerts on iOS and to contacts without the app | Android sends SMS from the user's own SIM; iOS opens one prefilled group message |
| Google Places and Routes APIs | Search, nearby police and hospitals, walking routes | Address search with the free platform geocoder (`geocoding` package); directions and nearby places open in the Google Maps app by deep link, as the app does today |

Stays free on Spark: Auth (email and Google sign-in), Firestore within its daily quota, Hosting for the live-location web page, Cloud Messaging, Remote Config, Crashlytics and Analytics.

- The current profile photo upload in `edit_profile_screen.dart` writes to Cloud Storage. On a Spark project it fails with a 402 or 403 error, so it is part of P0-3.
- Moving to Blaze later is a one-click upgrade; the free quotas still apply there. If that happens, the items marked deferred come back.

### Free-tier limits that can break features

| Limit | What would break | How v2 stays inside it |
| --- | --- | --- |
| Phone sign-in SMS (OTP) works on Blaze only | Phone number verification at sign-up | Phone OTP is dropped. Contact numbers are checked with the free "Send test" SMS from her own SIM (IMP-CON-4) |
| Firestore Spark daily quota: 50,000 reads, 20,000 writes, 20,000 deletes | Live location and journeys writing every few seconds | Write a position only after 25 m of movement and at most every 30 s; batch history writes; read contacts and zones from the offline cache, not on every screen open |
| Google Maps SDK needs a billing account on the Google Cloud project, even though mobile map loads cost $0 | The map screen shows blank tiles without one | Kept (D9): the existing key works, so a billing account is already set up. Restrict the key to the Maps SDK only so nothing paid can run on it |
| Google Play allows `SEND_SMS` only for default SMS apps or approved exceptions; "physical safety/emergency alerts" is one | Automatic SOS SMS on Android | Fill in the Permissions Declaration Form in Play Console under that exception. If Play rejects it, fall back to one prefilled group SMS that needs a single tap |
| Cloudflare Workers free plan has a daily request cap | Push alerts | Only SOS, check-in escalation and journey alerts go through the relay; routine notifications are local |
| Apple Developer Program fee ($99 a year) | Sign in with Apple and any iOS release | iOS stays out of v2 (Decision D2). Google Play's one-time registration fee is the only unavoidable cost |

## Current state

The app is about 4,700 lines of Dart across 31 files. About half the visible features are placeholders or dummy data. There is no backend code in the repo, no working test, and no state management in use, although the README names Provider and a Node.js service on Vercel.

| Area | What is in the repo today |
| --- | --- |
| Framework | Flutter, Dart SDK as in `pubspec.yaml`; Android `minSdk 23`, `targetSdk 33`, package `com.example.serenessa_first_version` |
| Backend | Firebase project `serenessa-5242a`: Auth, Firestore, Storage. Android only is configured in `firebase.json`; iOS is not set up |
| Auth | Email/password and Google sign-in (`lib/services/auth_service.dart`). The Facebook button does nothing |
| Maps | Two stacks side by side: `google_maps_flutter` (used) and `flutter_map` with OpenStreetMap (`map_screen.dart`, unused). Search uses the public Nominatim API and routes use the public OSRM demo server |
| Location | Three packages for one job: `geolocator`, `location`, `geocoding` |
| Messaging | `url_launcher` opens the SMS or WhatsApp app per contact. `another_telephony` is installed but never called |
| Unused packages | `provider`, `hive_flutter`, `cloud_functions`, `google_places_flutter`, `flutter_google_maps_webservices`, `custom_info_window`, `flutter_cache_manager`, `loading_animation_widget`, `smooth_page_indicator`, `flutter_dash` |
| Disabled packages | `flutter_background_service` and `flutter_local_notifications` are commented out, so nothing runs when the app is closed |
| Tests | `test/widget_test.dart` is the default counter test and fails against this app |

### File map

- `lib/main.dart`, `lib/routes.dart`, `lib/theme.dart`: start-up, named routes, four colour constants
- `lib/Screens/`: Home, SOS, Fake Call, Google Map, OSM Map, Location History, Login, Sign Up, Splash, Edit Profile, Details
- `lib/presentation/`: bottom nav bar, drawer, home grid cards, quick access cards, SOS button, an unused emergency contacts screen, a location history model
- `lib/data/`: SOS repository, location service, a SharedPreferences contacts service (unused), user profile model (file is named `user_profile..dart` with two dots)
- `lib/services/`: auth service, a permission helper (unused)
- `lib/onboarding/`: three-page onboarding

## Existing features audit

Of 20 user-facing features, 4 work end to end, 7 work partly and 9 are placeholders. The SOS, the core of the app, only opens draft messages; the user still has to press Send in each app, one contact at a time.

| # | Feature | Where | Status | What is wrong |
| --- | --- | --- | --- | --- |
| 1 | Splash screen | `splash_screen.dart` | Works | Always routes to onboarding; not in the start-up path in `main.dart`, so it never shows |
| 2 | Onboarding | `onboarding/` | Partial | Copy is from a reading app ("Bookmark & Highlight", "Download for Offline Access") |
| 3 | Email sign-up | `signUp_screen.dart` | Partial | Collects CNIC, phone and emergency contact, then saves none of them. No Firestore user document is created. No email verification, no password rules |
| 4 | Email login | `login_screen.dart` | Works | Display name is the part of the email before @. "Forgot your password?" is plain text, not a link |
| 5 | Google sign-in | `auth_service.dart` | Partial | Works on Android only; crashes with a null error if the user cancels the picker (`googleUser!`) |
| 6 | Facebook login | `login_screen.dart` | Placeholder | Empty `onPressed` |
| 7 | Logout | `navigation_drawer.dart` | Placeholder | Only closes the drawer and prints; the user cannot sign out |
| 8 | SOS | `SOS_screen.dart`, `sos_repository.dart` | Partial | Opens SMS/WhatsApp drafts one by one with a 1 s delay; user must press Send in each. Address under the button is hardcoded "Mirpurkhas, street # 32". No confirmation countdown, no cancel, no alert log |
| 9 | Emergency contacts | `edit_details_screen.dart` | Partial | Stored as bare phone strings with no name, no relation, no validation. A second unused screen and a SharedPreferences service duplicate this |
| 10 | Profile edit + photo | `edit_profile_screen.dart` | Partial | Writes `emergencyPhone` and `safeZone` (single values), while Details and SOS use `emergencyContacts` and `safeZones` (lists). The two screens disagree |
| 11 | Safe zones | `edit_details_screen.dart` | Placeholder | Free text strings only. No coordinates, no radius, no map picker, no geofence |
| 12 | Safe/unsafe zone status on Home | `Home.dart` | Placeholder | Static text "You're currently in your Safe/Unsafe Zone" |
| 13 | Map + route | `google_map_screen.dart` | Works | Search and routes use free public demo servers (Nominatim, OSRM) that forbid production traffic; routes are for driving, not walking. Search bar width is 10% of the screen |
| 14 | Police / hospital near me | `Home.dart` | Works | Opens a Google Maps search in a browser or the Maps app; nothing in-app |
| 15 | Fake call | `Fake_call_screen.dart` | Partial | Plays `sounds/ringing.mp3` and `sounds/silent.mp3`, which do not exist (the repo has `vivo-ringtone.mp3`, and `assets/sounds/` is not declared in `pubspec.yaml`), so it rings silently. Caller name "Baba" and a real-looking number are hardcoded. Starts instantly, no timer |
| 16 | Location history | `location_history_screen.dart` | Placeholder | Five hardcoded New York entries from 2023 |
| 17 | Live location | Home grid card | Placeholder | Shows a snackbar only |
| 18 | Community support | Home grid card | Placeholder | Shows a snackbar only |
| 19 | Settings, Address, Refer a Friend, Help | Drawer and grid | Placeholder | All print to the console only |
| 20 | Home search and notification icons, Emergency Contacts quick card | `Home.dart` | Placeholder | No action; the notification dot is always on |

The safety tips carousel on Home works (three tips, auto-advancing every 15 s).

## Phase 0: critical bugs and security fixes

These nine items block everything else: two can crash the app, three leave data or keys exposed, and the rest make other features unreliable. Fix them before any new work.

- **P0-1 Cold-start crash for logged-in users.** `routes.dart` builds `HomeScreen(userName: userName)` with `var userName;` (null) into a non-nullable `String`. A returning user who reopens the app hits a type error. Fix: Home reads the name from the user profile itself; remove the constructor parameter.
  - Accept: kill the app while logged in, reopen, Home shows the user's saved name.
- **P0-2 Google sign-in cancel crash.** `googleUser!` throws when the picker is closed. Return null quietly and keep the user on Login.
- **P0-3 One user data model.** Profile writes `emergencyPhone`/`safeZone`; Details and SOS read `emergencyContacts`/`safeZones`; sign-up writes nothing. Adopt the schema in Architecture, write the user document at sign-up, and add a one-time migration that folds old fields into the new ones.
  - Accept: a contact added on any screen appears on every other screen and is used by SOS.
- **P0-4 Firestore and Storage security rules.** The repo has no rules files. Add `firestore.rules` so a user can read and write only `users/{uid}/**`, deploy them, and add rule tests with the Firebase emulator.
- **P0-5 Exposed Google Maps key.** The Maps API key sits in `AndroidManifest.xml` in a public repo. Restrict it in Google Cloud Console to the app's package name and SHA-1 and to the Maps SDK only, rotate it, and move it into `local.properties` / `secrets.gradle`, which are git-ignored.
- **P0-6 Remove SMS read permissions.** `READ_SMS` and `RECEIVE_SMS` are declared but unused; Google Play rejects apps that declare them without being the default SMS app. Keep `SEND_SMS` only, and declare it in Play Console under the physical safety and emergency alerts exception.
- **P0-7 Working logout.** Sign out of Firebase and Google, clear local caches, return to Login with the back stack cleared.
- **P0-8 Fake call sound.** Declare `assets/sounds/` in `pubspec.yaml` and point the player at a real bundled ringtone with a looping mode.
- **P0-9 iOS cannot run.** No location usage strings in `Info.plist` and no `GoogleService-Info.plist`. Add both, register the iOS app in Firebase, and add the Maps key for iOS.

Also in Phase 0: replace the default counter test, rename `user_profile..dart`, delete dead files (`map_screen.dart`, `presentation/emergency_contacts.dart`, `data/contacts_service.dart`, the 400-line commented copy in `edit_details_screen.dart`), and remove unused packages.

## Improvements to existing features

The biggest upgrade is the SOS: it must send itself, keep sending location, and work offline. Everything else here brings an existing screen up to production standard.

### SOS

- **IMP-SOS-1 Automatic sending.** Send SMS in the background with `another_telephony` on Android (no Send button per contact). In parallel, contacts who have the app get a push notification through the free relay (see Free-tier constraint). iOS cannot send SMS silently, so it opens one prefilled group message.
  - Accept: on Android with mobile data off, all contacts receive an SMS within 10 s of the trigger, with no extra tap.
- **IMP-SOS-2 Countdown and cancel.** A 5-second countdown with a large Cancel button and vibration, so pocket presses do not alarm the family. Length is set in Settings (0 to 10 s).
- **IMP-SOS-3 Live location during an emergency.** After the first alert, keep sending position every 30 s to a share link (see NEW-1) until the user marks herself safe. The first message carries the link, not just a static pin.
- **IMP-SOS-4 Richer alert message.** Name, time, address from reverse geocoding, battery level, and the live link. Example: `Ayesha needs help. 9:42 pm, near F-7 Markaz, Islamabad. Battery 18%. Live location: <link>`.
- **IMP-SOS-5 "I'm safe" follow-up.** One tap ends the emergency, stops tracking and messages every contact that she is safe.
- **IMP-SOS-6 Real current address.** Replace the hardcoded "Mirpurkhas" text with the live reverse-geocoded address and a small map preview.
- **IMP-SOS-7 Alert log.** Write every SOS (time, location, who was notified, delivery result, cancelled or not) to `users/{uid}/sos_events`.
- **IMP-SOS-8 Offline queue.** No signal: SMS still goes out; the push alerts retry when the network returns.

### Emergency contacts

- **IMP-CON-1 Structured contacts.** Name, phone in E.164 format, relation, priority order, and channels (SMS, WhatsApp, push). Limit 5.
- **IMP-CON-2 Pick from phonebook** with `flutter_contacts`, plus manual entry with country-code picker and validation.
- **IMP-CON-3 Contact consent.** On adding, the contact gets an SMS saying she added them as a trusted contact, with an opt-out. Contacts who install the app link automatically by phone number.
- **IMP-CON-4 Test alert.** A "Send test" button that sends a clearly marked test message, so she knows the setup works.
- Make the Home "Emergency Contacts" quick card open this screen.

### Sign-up, login and profile

- **IMP-AUTH-1 Sign-up that saves.** Create the user document with name, phone and first emergency contact. Drop CNIC unless there is a real verification use (Decision D4); storing ID numbers is a liability.
- **IMP-AUTH-2 Phone number** check without paid OTP. Firebase phone sign-in SMS needs Blaze, so validate the format with \`libphonenumber\` and confirm her number by a one-time test SMS she sends herself from the app.
- **IMP-AUTH-3 Email verification and password reset.** Wire "Forgot your password?" to `sendPasswordResetEmail`. Password minimum 8 characters with a strength hint.
- **IMP-AUTH-4 Remove the Facebook button** or implement it (Decision D5). Sign in with Apple, which the App Store requires alongside Google sign-in, comes with the iOS release after v2.
- **IMP-AUTH-5 Merge Profile and Details** into one Profile screen with sections: personal info, emergency contacts, safe zones, medical info (blood group, allergies, conditions, shown to responders only on request).
- **IMP-AUTH-6 Account deletion** inside the app, which both stores require. It deletes Auth, Firestore data and Storage images.

### Safe zones

- **IMP-ZONE-1 Real zones.** Pick a point on the map or search an address, set a radius (100 to 1,000 m), name and icon (Home, Work, University, Custom). Store lat, lng and radius.
- **IMP-ZONE-2 Geofencing in the background.** Detect entry and exit with the `geofence_service` or `native_geofence` package even when the app is closed. Limit 10 zones.
- **IMP-ZONE-3 Exit prompt.** On leaving a zone at night hours, show a notification: "You left Home. Share live location?" with Share and Not now actions (this is the README's planned exit notification).
- **IMP-ZONE-4 Arrival notice.** Optionally tell chosen contacts automatically when she arrives at a zone ("Ayesha reached Home, 10:14 pm").
- **IMP-ZONE-5 Live Home status.** Replace the static Home text with the real state: in a named zone, outside zones, or in an area flagged unsafe.

### Map

- **IMP-MAP-1 One map stack.** Keep `google_maps_flutter`, delete `flutter_map` and `map_screen.dart`.
- **IMP-MAP-2 Production search and routes.** Search addresses with the free platform geocoder. For a route, open the Google Maps app in walking mode by deep link. Public Nominatim and OSRM servers forbid app traffic, and Google Places and Routes are paid.
- **IMP-MAP-3 Layers.** Show safe zones, nearby police stations and hospitals (from a curated list in Firestore), and unsafe areas (NEW-5) as toggles.
- **IMP-MAP-4 Fix the search bar** (currently 10% of screen width) and the map's padding behind the bottom bar.

### Police and hospitals near me

- **IMP-NEAR-1** Open the search in the Google Maps app rather than the browser. Later, an in-app list from a curated Firestore list of police stations and hospitals per city, with distance, Call and Directions buttons.
- **IMP-NEAR-2 Pakistan helplines.** One-tap dialing for 15 (Police), 1122 (Rescue), 1099 (Human Rights helpline), 1043 (Women Protection, Punjab) and the Federal Ombudsperson for harassment, set per region from a Firestore config document so numbers can change without an app update. Verify each number before release.

### Fake call

- **IMP-FAKE-1 Realistic incoming call screen** that looks like the native Android dialer, with a looping ringtone and vibration.
- **IMP-FAKE-2 Custom caller** name, number and photo chosen by the user; remove the hardcoded "Baba" and number.
- **IMP-FAKE-3 Delay timer** (now, 10 s, 30 s, 1 min, 5 min) so she can trigger it discreetly, plus a home-screen widget or notification action to start it.
- **IMP-FAKE-4 Recorded voice** playing after pick-up (a bundled "Where are you? I'm coming to pick you up" clip, or her own recording).

### Location history

- **IMP-HIST-1 Real data.** Show her own SOS events, journeys and shared-location sessions from Firestore, newest first, with a map preview each. Remove the New York dummy data.
- **IMP-HIST-2 Retention control.** Auto-delete after 30 days by default, with a Settings option and a "Delete all" button.

### Onboarding and Home

- **IMP-ONB-1 Real onboarding copy** about SOS, safe zones and the trusted circle, ending in a guided setup: grant permissions with a reason screen before each system prompt, add at least one contact, set the Home zone, send a test alert.
- **IMP-ONB-2 Splash in the start-up flow** with the Serenessa logo while auth state loads, instead of a bare spinner.
- **IMP-HOME-1 Every Home control works.** Grid cards open Live Location, Community and Settings. Remove the search icon unless it searches something. Show the notification dot only when there are unread notifications.
- **IMP-HOME-2 Drawer clean-up.** Address opens Safe zones; Refer a Friend opens the share sheet with a store link; Help opens Help and FAQ (NEW-10).

### Design system

- **IMP-UI-1 One theme.** A `ThemeData` with colour scheme from the brand (`#58465B` primary, `#CAB6CD` secondary), one font through `google_fonts`, and shared components (buttons, inputs, cards). Remove hardcoded colours from screens.
- **IMP-UI-2 Dark mode,** which also suits night-time use.
- **IMP-UI-3 Accessibility.** Touch targets at least 48 dp, labels for screen readers on all icons, text that scales to 200%, contrast at WCAG AA.
- **IMP-UI-4 Urdu language** alongside English with `flutter_localizations` and ARB files, right-to-left layout included (README's planned multi-language support).

## New features

Twelve new features, ordered by how much safety each adds. NEW-1 to NEW-4 are the must-haves for a credible launch; NEW-5 onwards can follow.

| ID | Feature | Phase | Priority |
| --- | --- | --- | --- |
| NEW-1 | Live location sharing | 2 | Must |
| NEW-2 | Hidden SOS triggers | 2 | Must |
| NEW-3 | Safety check-in timer | 2 | Must |
| NEW-4 | Journey mode ("Walk me home") | 3 | Must |
| NEW-5 | Unsafe areas map | 3 | Should |
| NEW-6 | Community reports | 3 | Should |
| NEW-7 | Evidence capture (after v2, needs Storage) | 3 | Should |
| NEW-8 | Trusted circle app for contacts | 3 | Should |
| NEW-9 | Notifications centre | 2 | Should |
| NEW-10 | Help, FAQ and legal rights | 2 | Should |
| NEW-11 | Settings and privacy | 2 | Must |
| NEW-12 | AI risk prediction | 4 | Could |

### NEW-1 Live location sharing

Share live position with chosen contacts for 15 min, 1 h, 8 h or until stopped. Contacts without the app get a web link that shows a live map (a small Firebase Hosting page reading a share document by unguessable token). Position updates every 10 to 30 s while moving, slower when still, to save battery.

- Runs as an Android foreground service with a persistent notification and a Stop button; on iOS with background location mode.
- The share expires on its own; expired links show "This share has ended".
- Accept: phone locked in a pocket for 20 minutes, the web link keeps moving.

### NEW-2 Hidden SOS triggers

Ways to raise SOS without unlocking the phone or opening the app:

- Shake the phone hard 3 times (sensitivity in Settings).
- Press the power button 5 times quickly (Android).
- Hold both volume buttons for 3 s while the app's service runs (Android).
- A home-screen widget and a quick settings tile.
- iOS: a Siri Shortcut and an Action button shortcut, since iOS blocks hardware-button listening.

All triggers go through the countdown in IMP-SOS-2. Each can be switched off.

### NEW-3 Safety check-in timer

She sets a timer before a risky moment (a ride, a meeting): "Check on me in 30 minutes". When it ends, the app asks "Are you safe?" with a PIN. No answer within 2 minutes, or a duress PIN entered, sends SOS automatically. Timers survive app close and phone restart.

### NEW-4 Journey mode ("Walk me home")

She picks a destination and contacts; the app works out the expected arrival time on the walking route. Contacts follow live. The app alerts contacts if she stops for over 5 minutes off-route, strays more than 300 m from the route, or is 15 minutes late, after first asking her. Arrival ends the journey and tells contacts she arrived.

### NEW-5 Unsafe areas map

A heat layer of areas reported unsafe, filtered by time of day (the README's "7 pm to 8 am" idea). Sources: approved community reports (NEW-6) and an admin-curated list. Entering a high-risk area at night triggers a gentle prompt to start Journey mode. Data is aggregated into map tiles or geohash cells so no single report reveals a person.

### NEW-6 Community reports

Anonymous reports of harassment or unsafe spots: category, time, approximate location (snapped to 100 m), optional text. Others can upvote "I felt unsafe here too". Includes a report button for abuse, keyword filtering, and an admin moderation queue before reports show on the map. No usernames or photos are public.

### NEW-7 Evidence capture

During an SOS, optionally record audio (and video on request) in short chunks uploaded straight to Storage, so evidence survives if the phone is taken. Files are encrypted at rest, visible only to the user and, if she chooses, her contacts. Off by default; needs clear consent and local-law notes (Decision D6). Deferred while v2 is free-only, because it needs Cloud Storage.

### NEW-8 Trusted circle app for contacts

Contacts who install Serenessa get a Guardian view: incoming SOS as a high-priority full-screen notification with sound even on silent, a live map, one-tap call, and "I'm on my way" / "Called police" replies that the user sees. Uses FCM high-priority messages.

### NEW-9 Notifications centre

One inbox for zone exits, check-in reminders, contact replies, share expiry and community alerts. Backs the bell icon on Home. Uses `flutter_local_notifications` and FCM.

### NEW-10 Help, FAQ and legal rights

How each feature works, what to do in an emergency, and a plain-language summary of women's legal protections in Pakistan (Protection against Harassment of Women at the Workplace Act 2010, Prevention of Electronic Crimes Act 2016 for online harassment) with how to file a complaint. Content lives in Firestore so it can be edited without a release, and is reviewed by a lawyer before launch.

### NEW-11 Settings and privacy

SOS countdown length, trigger switches, contacts' channels, history retention, language, theme, a discreet mode (app icon and name disguised as a calculator or notes app on Android), app PIN, data export and account deletion. Includes a clear privacy policy screen.

### NEW-12 AI risk prediction

The README's planned future feature: predict risk for a place and time from community reports, time of day, lighting and crowd data. Start simple (a weighted score per geohash cell and hour computed by a cron trigger on the free relay); consider a model only once there are thousands of reports. Shown as a risk level on Journey routes, never as a guarantee.

## Architecture and data model

Rebuild the app as feature folders with three layers (UI, state, data), Riverpod for state and go\_router for navigation. Screens never call Firebase directly; repositories do. Emergency logic lives in services that also run in the background.

### Stack choices

| Concern | Choice | Replaces |
| --- | --- | --- |
| State | `flutter_riverpod` (Decision D7) | `setState` everywhere, unused `provider` |
| Navigation | `go_router` with an auth redirect | Mixed named routes and `MaterialPageRoute` pushes |
| Location | `geolocator` only | `geolocator` + `location` + `geocoding` overlap (keep `geocoding` for addresses) |
| Background | `flutter_background_service` (Android foreground service), iOS background location mode | Nothing |
| Geofencing | `native_geofence` or `geofence_service` | Nothing |
| Notifications | `firebase_messaging` + `flutter_local_notifications` | Nothing |
| SMS | `another_telephony` (Android), server provider (Decision D1) | `url_launcher` drafts |
| Backend | A free Cloudflare Workers relay (TypeScript) in `/relay` in this repo | The README's Vercel service, which is not in the repo |
| Local storage | `shared_preferences` for flags, `hive` for an offline cache of contacts and the SOS queue | Ad-hoc SharedPreferences |
| Crash and analytics | Firebase Crashlytics, Analytics with no location data | Nothing |
| Config | Firebase Remote Config for helplines and feature flags; `--dart-define` for keys | Keys in source |

### Folder structure

```text
lib/
  main.dart
  app/            router.dart, theme.dart, l10n/
  core/           widgets/, utils/, constants/, errors/
  services/       location_service, background_service, geofence_service,
                  sms_service, notification_service, permission_service
  features/
    auth/         data/ (auth_repository), state/, ui/ (login, signup, verify_phone, reset)
    onboarding/
    home/
    sos/          data/ (sos_repository), state/ (sos_controller), ui/
    contacts/
    zones/
    live_share/
    journey/
    check_in/
    fake_call/
    history/
    community/
    help/
    settings/
    profile/
relay/            src/ sendPush.ts, moderation.ts, riskScore.ts (Cloudflare Workers)
web_share/        live location web page (Firebase Hosting)
firestore.rules
storage.rules
test/  integration_test/
```

### Firestore schema

| Path | Key fields | Who can read |
| --- | --- | --- |
| `users/{uid}` | `name`, `phone` (E.164), `phoneVerified`, `photoUrl`, `language`, `medical` {bloodGroup, allergies, conditions}, `settings` {sosCountdownSec, triggers, retentionDays, discreetMode}, `fcmTokens[]`, `createdAt` | Owner |
| `users/{uid}/contacts/{id}` | `name`, `phone`, `relation`, `priority`, `channels[]`, `linkedUid?`, `consentStatus` | Owner |
| `users/{uid}/zones/{id}` | `name`, `type`, `lat`, `lng`, `radiusM`, `notifyOnArrive[]`, `activeHours` | Owner |
| `users/{uid}/sos_events/{id}` | `startedAt`, `endedAt`, `trigger`, `startLocation`, `status` (active, cancelled, resolved), `deliveries[]` {contactId, channel, status}, `shareId` | Owner, linked contacts during the event |
| `users/{uid}/journeys/{id}` | `destination`, `route`, `eta`, `status`, `contacts[]` | Owner, chosen contacts |
| `users/{uid}/check_ins/{id}` | `dueAt`, `status`, `escalatedAt?` | Owner |
| `shares/{token}` | `ownerUid`, `ownerName`, `lastLocation`, `updatedAt`, `expiresAt`, `active` | Anyone holding the token (read only; token is 128-bit random) |
| `reports/{id}` | `category`, `geohash` (100 m), `hourOfDay`, `text?`, `upvotes`, `status` (pending, approved, rejected); no uid stored in the public doc | Approved: all signed-in users |
| `config/helplines` | per region list of `{name, number}` | All |

The current fields `emergencyContacts`, `emergencyPhone`, `safeZones`, `safeZone`, `firstName`/`lastName` migrate into this schema once (P0-3).

### Engineering standards for Claude Code

- `flutter analyze` with zero warnings, `very_good_analysis` or `flutter_lints` strict rules; `dart format` on every file.
- No `print`; use a logger that is silent in release builds.
- Unit tests for every repository and controller on the emergency path (SOS, check-in, journey, geofence), widget tests for the SOS screen, an integration test for sign-up to first SOS. Target at least 70% coverage on `features/sos`, `features/check_in`, `services/`.
- Firestore and Storage rules tested with the emulator.
- GitHub Actions: analyze, test and build an APK on every pull request.
- Package id changes from `com.example.serenessa_first_version` to a real one (Decision D8) before the first store upload; `targetSdk` raised to the level Google Play currently requires.

## Roadmap

Five phases, each closed by a gate that must pass before the next starts. Phase 1 is the heart of v2: an SOS that reaches every contact with no extra tap.

&#91;embedded content: Serenessa v2 roadmap · 5 phases, 4 gates\]

Phase 0 fixes what breaks today; Phase 1 rebuilds the emergency path on the new architecture; Phases 2 to 4 add protection that works without the user opening the app.

### Items by phase

- **Phase 0:** P0-1 to P0-9, dead-code clean-up, CI.
- **Phase 1:** IMP-SOS-1 to 8, IMP-CON-1 to 4, IMP-AUTH-1 to 6, folder restructure.
- **Phase 2:** IMP-ZONE-1 to 5, NEW-1, NEW-2, NEW-3, NEW-9, NEW-10, NEW-11, IMP-NEAR, IMP-FAKE, IMP-HIST, IMP-ONB, IMP-HOME, IMP-UI.
- **Phase 3:** NEW-4, NEW-5, NEW-6, NEW-8, IMP-MAP-1 to 4. NEW-7 (needs Storage) and iOS (needs the paid Apple account) wait until after v2.
- **Phase 4:** NEW-12.

### Definition of done (every item)

- [ ] Acceptance criteria pass on a real Android device, and the feature costs nothing to run on the Spark plan
- [ ] Works with location permission denied, mobile data off, and battery saver on, or explains clearly why it cannot
- [ ] `flutter analyze` clean, tests added and passing in CI
- [ ] No secrets in the repo; Firestore rules updated and tested for new collections
- [ ] Strings in ARB files (English and Urdu), screens usable at 200% text size
- [ ] Commit and PR reference the item ID

### Briefing Claude Code

Give Claude Code one phase at a time with a prompt like this:

```text
Read SERENESSA_SPEC.md. Implement Phase 0 (items P0-1 to P0-9 and the clean-up).
Work on a branch named phase-0. Before writing code, list the files you will
change per item and wait for my OK. Commit once per item with the item ID in
the message. Run flutter analyze and flutter test before each commit. Stop and
ask if a Decision (D1 to D8) is needed.
```

Export this doc as Markdown and save it as `SERENESSA_SPEC.md` in the repo root so Claude Code can read it.

## Open decisions

Nine choices change what gets built. Answer each before its phase starts; the suggested default is what Claude Code should use if no answer is given.

| ID | Decision | Options | Suggested default | Needed by |
| --- | --- | --- | --- | --- |
| D1 | How SOS messages are sent | Phone SMS only (free, Android only) · plus a paid SMS/WhatsApp provider such as Twilio or a local Pakistani gateway (works on iOS, costs per message) | Decided: phone SMS on Android + free FCM push, no paid provider | Phase 1 |
| D2 | Target platforms | Android only · Android and iOS | Android only for v2; iOS needs the paid Apple Developer Program | Phase 0 |
| D3 | Launch region | Pakistan only · wider | Pakistan; helplines and legal content for Pakistan | Phase 2 |
| D4 | Keep CNIC at sign-up | Drop it · keep with a verification purpose | Drop it | Phase 1 |
| D5 | Facebook login | Remove · implement | Remove | Phase 1 |
| D6 | Evidence recording | Audio only · audio and video · leave out | Audio only, off by default | Phase 3 |
| D7 | State management | Riverpod · Provider (named in the README) · Bloc | Riverpod | Phase 0 |
| D8 | Final app name and package id | e.g. `com.serenessa.app` | Needs Maaz's answer | Before first store upload |

**D9 Map provider: decided.** Keep the Google Maps SDK (`google_maps_flutter`) that works today. Mobile map loads cost $0, and the project's existing billing setup stays as it is. Use only the Maps SDK on that key: no Places, Routes or Geocoding API calls, since those are billed. Restrict the key to the Maps SDK for Android (P0-5) so no paid API can run on it.

D1 is settled: SMS from the phone plus free push, no paid provider (see Free-tier constraint). Also to confirm: who moderates community reports (NEW-6), who owns the Firebase project, and the support email for the stores.
