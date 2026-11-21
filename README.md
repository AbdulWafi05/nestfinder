# NestFinder

**A mobile application for room and house rental for university students.**

NestFinder is an Android app that connects university students with local landlords for room and house rentals. This project presents how to choose a rental place for a student near the university campus. Besides, students can search and filter rental listings, see them on a map with distance to campus, request viewings, reserve rooms and check housemate compatibility. Landlords can list properties and manage incoming requests in one place.

This project was developed for the Mobile Application course (Group 8), Fakulti Sains Komputer dan Teknologi Maklumat, UTHM. It is currently built around Universiti Tun Hussein Onn Malaysia (UTHM) in Parit Raja, Batu Pahat, and is designed to be extended to other campuses.

---

## Table of contents
1. [What is NestFinder?](#1-what-is-nestfinder)
2. [Why did we build it?](#2-why-did-we-build-it)
3. [Features](#3-features)
4. [Proposal vs. final implementation](#4-proposal-vs-final-implementation)
5. [Software, tools and extensions used](#5-software-tools-and-extensions-used)
6. [Applications and services used](#6-applications-and-services-used)
7. [Flutter packages used](#7-flutter-packages-used)
8. [APIs used](#8-apis-used)
9. [Security](#9-security)
10. [Project structure](#10-project-structure)
11. [How to run (tutorial)](#11-how-to-run-tutorial)
12. [Building the APK](#12-building-the-apk)
13. [Known issues and build notes](#13-known-issues-and-build-notes)
14. [Team](#14-team)

---

## 1. What is NestFinder?

| | |
|---|---|
| **Type** | Android mobile application (built with Flutter) |
| **Purpose** | Room and house rental platform for university students |
| **Users** | Students, landlords and an admin |
| **Area covered** | Around UTHM, Parit Raja, Batu Pahat (extendable to other universities) |
| **Backend** | Supabase (database, authentication, storage and edge functions) |

| User | What they do in the app |
|---|---|
| **Student** | Search and filter listings by budget, type and distance, view them on a map, watch video tours, request viewings, reserve a room with a deposit, chat with landlords and check housemate compatibility |
| **Landlord** | Add and edit listings with photos, videos and a map pin, accept or reject viewing and booking requests, and view insights on their listings |
| **Admin** | Review reports, activate or remove listings and view platform statistics |

## 2. Why did we build it?

Many students rent a room or house near campus because on-campus hostels are limited. Finding one is hard because:

| Problem | How NestFinder helps |
|---|---|
| Listings are scattered across social media, calls and messages | All listings are in one app with search and filters |
| Students rarely see the distance to campus | Map view with listing pins and distance information |
| It is hard to tell if a listing or landlord is genuine | Landlord verification, a verified badge and a report system |
| Viewing and booking are handled manually | Viewing and booking requests with status tracking |
| Students do not know who they will share a house with | Housemate compatibility based on lifestyle preferences |
| Paying a deposit is uncertain and informal | Deposit checkout through Stripe |

**Objectives (from the proposal):**
1. Identify the challenges students face in finding rental accommodation, and the requirements of students and landlords.
2. Develop an Android app that connects students with landlords, with search filters, property listings, map-based distance, viewing and booking management, and a deposit payment.
3. Test the functionality, performance and security of the app through test cases and report the results.

## 3. Features

**Student side**
- Register and log in with email and password, email code (OTP) or Google
- Optional multi-factor authentication (MFA)
- Home and search with filters (budget, property type, distance)
- Map view of listings (OpenStreetMap)
- Property details with photo gallery, video tour, facilities, house rules and landlord contact (including WhatsApp)
- Viewing requests and booking tracking with status labels
- Deposit and installment payment through Stripe
- Favorites and booking history
- Housemate compatibility based on lifestyle preferences
- In-app chat with photo and video sharing
- Push and in-app notifications
- Saved addresses, profile settings, and account deactivation or deletion

**Landlord side**
- Landlord application with document upload
- Dashboard with listing and pending-request counts
- Add and edit listings (photos, video, location pin)
- Request management: accept, reject, approve booking and mark as paid
- Public landlord profile

**Admin side**
- Platform statistics
- Review user reports
- Activate, deactivate or remove listings

---

## 4. Proposal vs. final implementation

The original proposal planned a Firebase-based app. During development some choices changed. This table shows what was proposed and what the final app actually uses.

| Area | Proposed | Final implementation | Status |
|---|---|---|---|
| Authentication | Firebase Authentication | Supabase Auth | Changed |
| Database | Cloud Firestore | Supabase (PostgreSQL) | Changed |
| File storage (photos and videos) | Cloud Storage for Firebase | Supabase Storage | Changed |
| Push notifications | Firebase Cloud Messaging | Firebase Cloud Messaging, sent from a Supabase edge function | As proposed |
| Maps | OpenStreetMap with `flutter_map` | `flutter_map` and `latlong2` | As proposed |
| Device location | `geolocator` | Dependency declared, but not imported anywhere in `lib/` | Not used |
| Photo and video picking | `image_picker`, `video_player` | `file_picker` for selecting files, `video_player` for playback | Changed |
| Opening external links | `url_launcher` (optional) | `url_launcher` (phone, maps, WhatsApp) | As proposed |
| Deposit payment | Simulated payment only | Stripe PaymentSheet and Checkout | Changed |
| Housemate compatibility | Dart logic comparing preferences | `lifestyle.dart` and `housemate_pages.dart` | As proposed |
| In-app chat | Listed as **future work** | Implemented | Added |
| Admin role | Mentioned in the design section | Implemented | As proposed |
| MFA | Not in the proposal | Implemented | Added |
| Email notifications | Not in the proposal | Brevo email API (report emails) | Added |
| Tenancy agreement support | Future work | Not implemented | Not done |

**Proposed packages not in the final `pubspec.yaml`:** `firebase_auth`, `cloud_firestore`, `firebase_storage`. **Declared but unused in `lib/`:** `geolocator`, `image_picker`.

---

## 5. Software, tools and extensions used

| Tool | Purpose |
|---|---|
| [Flutter SDK](https://docs.flutter.dev/get-started/install) and Dart | Build the Android app |
| Visual Studio Code | Code editor |
| Android Studio / Android SDK | Android build tools and emulator |
| Gradle | Android build system (R8 used for release shrinking) |
| Git and GitHub | Version control and teamwork |
| Figma | UI wireframes and prototypes |
| Supabase CLI | Deploy edge functions and manage secrets |
| Stripe Dashboard | Test payments and webhook setup |

**Recommended VS Code extensions**

| Extension | Purpose |
|---|---|
| Flutter | Run, debug and hot reload |
| Dart | Language support |
| Pubspec Assist (optional) | Add packages faster |
| GitLens (optional) | Git history |

## 6. Applications and services used

| Service | Used for |
|---|---|
| **Supabase** | PostgreSQL database, authentication (email, OTP, Google, MFA), file storage and edge functions |
| **Firebase Cloud Messaging** | Push notifications when the app is closed (FCM only, no other Firebase services) |
| **Stripe** | Deposit payments, saved cards and webhooks |
| **OpenStreetMap** | Map tiles |
| **Brevo** | Sending report emails |
| **Google Sign-In** | Login with a Google account through Supabase OAuth |
| **WhatsApp** | Contact a landlord through a `wa.me` link |
| **Netlify** | Support Payment Received / Declined |

**Supabase storage buckets:** `property-images`, `property-videos`, `chat-media`, `landlord-docs`.

**Main database tables:** `profiles`, `properties`, `bookings`, `booking_installments`, `favorites`, `messages`, `notifications`, `notification_settings`, `addresses`, `payment_preferences`, `landlord_applications`.

**Supabase edge functions** (in `supabase/functions/`):

| Function | Purpose |
|---|---|
| `create-checkout` | Create a Stripe checkout session |
| `verify-payment` | Confirm a payment |
| `payment-methods` | Manage saved cards |
| `stripe-webhook` | Receive Stripe payment events |
| `booking-manage` | Booking actions that need the secret key |
| `send-push` | Send push notifications through FCM |
| `report-email` | Email reports through Brevo |

## 7. Flutter packages used

| Package | Used for |
|---|---|
| `supabase_flutter` | Auth, database, storage and edge function calls |
| `flutter_map`, `latlong2` | Map and coordinates |
| `flutter_stripe` | Payment sheet and saved cards |
| `firebase_core`, `firebase_messaging` | Push notifications |
| `video_player` | Listing and chat video playback |
| `file_picker` | Choosing photos and videos |
| `url_launcher` | Opening phone, map and WhatsApp links |
| `shared_preferences` | Local settings |
| `geolocator`, `image_picker` | Declared, not currently used |
| `flutter_lints` (dev) | Code style checks |

## 8. APIs used

| API | Used for | Where |
|---|---|---|
| Supabase Auth API | Sign up, sign in, OTP, password reset, Google OAuth, MFA | App |
| Supabase Database (REST and RPC) | Listings, bookings, chat, notifications, admin actions | App |
| Supabase Storage API | Upload and load images, videos and documents | App |
| Supabase Edge Functions | Server-side payment, push and email logic | App to server |
| Stripe API | Checkout sessions, payment methods, webhooks | Edge functions and the Stripe SDK |
| Firebase Cloud Messaging HTTP v1 (`fcm.googleapis.com`) | Send push notifications | `send-push` function |
| Google OAuth 2.0 (`oauth2.googleapis.com`) | Authenticate the FCM service account | `send-push` function |
| Brevo SMTP API (`api.brevo.com`) | Send report emails | `report-email` function |
| OpenStreetMap tile server (`tile.openstreetmap.org`) | Map tiles | App |
| WhatsApp click-to-chat (`wa.me`) | Message landlords | App |

> OpenStreetMap's public tile server has a usage policy for heavy use. Check it before releasing the app publicly.

## 9. Security

| Area | What is used |
|---|---|
| **Authentication** | Supabase Auth with email and password, email OTP codes and Google sign-in |
| **Multi-factor authentication** | Optional MFA with enroll, challenge and verify, plus assurance level checks |
| **Password recovery** | Reset using a verified code |
| **Role-based access** | Separate student, landlord and admin roles, with landlord roles synced on the server |
| **Landlord verification** | Landlords apply with documents stored in a dedicated `landlord-docs` bucket |
| **Secret keys kept off the device** | The Stripe secret key, the Supabase service role key, the Stripe webhook secret, the Brevo key and the FCM service account are only used in edge functions as environment secrets. The app contains only the Supabase publishable key and the Stripe publishable key |
| **Server-side logic for sensitive actions** | Payments, booking approval, admin actions and account deletion go through Supabase RPC functions or edge functions |
| **Payment safety** | Stripe handles card data (the app never sees card numbers), the webhook is verified with a signing secret and checkout return URLs are restricted to allowed origins |
| **Input validation** | `validators.dart` strips control characters, blocks unsafe characters in names and checks email, phone and ID formats |
| **Account controls** | Users can deactivate, reactivate or delete their account, and report listings or users |
| **Network** | All backend and map traffic uses HTTPS |
| **Android permissions** | Only internet, notifications and location |
| **Secrets in Git** | `android/app/google-services.json`, `build/` and local properties are listed in `.gitignore` |

**Before going public, also check:**
- Row Level Security (RLS) is enabled with policies on every Supabase table and storage bucket. The SQL setup is not stored in this repository, so confirm it in the Supabase dashboard.
- `lib/config.dart` holds your project URL and publishable keys. These are designed to be public, but they are safe only if RLS is on. Never put a secret key (`sk_...` or `service_role`) in the app.

---

## 10. Project structure

```
nestfinder/
├── lib/
│   ├── main.dart                  # App entry point
│   ├── config.dart                # Supabase, Stripe and Firebase identifiers
│   ├── theme.dart, strings.dart   # Styling and text
│   ├── auth_pages.dart            # Login and registration
│   ├── auth_service.dart          # Auth interface
│   ├── supabase_auth_service.dart # Supabase auth implementation
│   ├── mfa_pages.dart, mfa_service.dart
│   ├── home_pages.dart, search_page.dart
│   ├── property_detail_page.dart
│   ├── rental_flow.dart, checkout_page.dart, payment_*.dart
│   ├── chat_pages.dart, chat_service.dart
│   ├── housemate_pages.dart, lifestyle.dart
│   ├── landlord_*.dart            # Landlord screens and services
│   ├── admin_*.dart               # Admin screens and services
│   ├── push_service.dart, notification_*.dart
│   └── validators.dart            # Input validation
├── supabase/
│   └── functions/                 # Edge functions (payments, push, email)
├── android/                       # Android project
├── docs/wireframes/               # Wireframes
├── pubspec.yaml
└── README.md
```

---

## 11. How to run (tutorial)

### Step 1: Install the prerequisites

| Requirement | Notes |
|---|---|
| Flutter SDK | Dart `^3.7.0`. Check with `flutter --version` |
| Android Studio or Android SDK | Accept the licenses |
| VS Code (optional) | With the Flutter and Dart extensions |
| Android phone with USB debugging, or an emulator | To run the app |
| Supabase account | Free tier is enough |
| Stripe account | Use **test mode** |
| Firebase project (optional) | Only needed for push notifications when the app is closed |
| Supabase CLI | To deploy edge functions |

Then run this and fix anything marked with a red cross:

```powershell
flutter doctor
flutter doctor --android-licenses
```

### Step 2: Get the code

```powershell
git clone <your-repo-url>
cd nestfinder
flutter pub get
```

### Step 3: Set up Supabase

1. Create a project at [supabase.com](https://supabase.com).
2. Create the tables, functions and storage buckets the app expects (listed in [section 6](#6-applications-and-services-used)). The database SQL is **not** included in this repo, so ask the team for the schema, or export it from the original project with `supabase db dump`.
3. Turn on **Row Level Security** and add policies.
4. In **Authentication > Providers**, enable Email and (optionally) Google, and enable MFA (TOTP).
5. Go to **Project Settings > API** and copy the **Project URL** and the **publishable (anon) key**.

### Step 4: Configure the app

Open `lib/config.dart` and fill in your own values:

| Setting | Where to get it |
|---|---|
| `supabaseUrl`, `supabaseKey` | Supabase, Project Settings, API (publishable key only) |
| `stripePublishableKey` | Stripe, Developers, API keys (`pk_test_...`) |
| `kFirebaseApiKey`, `kFirebaseAppId`, `kFirebaseSenderId`, `kFirebaseProjectId` | Firebase console, Project settings, your Android app (optional: leave empty to switch off push when the app is closed) |

> The app's Firebase package name is `com.example.nestfinder`. Use the same name when you register the Android app in Firebase.

### Step 5: Deploy the edge functions and secrets

Log in and link your project:

```powershell
supabase login
supabase link --project-ref <your-project-ref>
```

Set the secrets (these stay on the server, never in the app):

```powershell
supabase secrets set STRIPE_SECRET_KEY=sk_test_xxx
supabase secrets set STRIPE_WEBHOOK_SECRET=whsec_xxx
supabase secrets set FCM_SERVICE_ACCOUNT='<service account json>'
supabase secrets set BREVO_API_KEY=xxx MAIL_FROM_EMAIL=you@example.com MAIL_FROM_NAME=NestFinder
```

Deploy the functions:

```powershell
supabase functions deploy create-checkout
supabase functions deploy verify-payment
supabase functions deploy payment-methods
supabase functions deploy stripe-webhook
supabase functions deploy booking-manage
supabase functions deploy send-push
supabase functions deploy report-email
```

Then, in Stripe, add a webhook endpoint pointing to your `stripe-webhook` function URL.

### Step 6: Run the app

Connect your phone (or start an emulator), check it appears, then run:

```powershell
flutter devices
flutter run
```

Press `r` for hot reload and `R` for hot restart.

### Step 7: Test the main flows

| Role | Try this |
|---|---|
| Student | Register, search and filter, open a map pin, request a viewing, pay a deposit with Stripe test card `4242 4242 4242 4242` (any future date, any CVC) |
| Landlord | Apply as landlord, add a listing with photos and a pin, accept a request |
| Admin | Log in with an admin account and open the admin dashboard |

---

## 12. Building the APK

```powershell
dart run flutter_launcher_icons
flutter clean
flutter build apk
```

The release APK is created at `build/app/outputs/flutter-apk/app-release.apk`. Copy it to a phone and install it. Release builds are signed with debug keys by default, so create a proper keystore before publishing to the Play Store.

## 13. Known issues and build notes

These are fixes for problems we hit while building the release APK:

| Problem | Fix |
|---|---|
| R8 error: missing `com.stripe.android.pushProvisioning` classes | Add `-dontwarn com.stripe.android.pushProvisioning.**` to `android/app/proguard-rules.pro` and reference it in the release `buildTypes` |
| `file_picker` compiled against Android 34 but a dependency needs 36 | Set `compileSdk = 36` in `android/app/build.gradle.kts` and force it for all plugin subprojects in `android/build.gradle.kts` |
| `lintVitalAnalyzeRelease` fails for `stripe_android` (cannot resolve `play-services-tapandpay`) | Disable the `lintVital*` tasks in `android/build.gradle.kts` |
| Kotlin Gradle Plugin (KGP) warning for `firebase_core` and `stripe_android` | Warning only, no action needed for now |
| Touch 'n Go eWallet | Not supported by Stripe, so it is switched off (`kTngEnabled = false`) |

---

## 14. Team

Group 8, UTHM.

| Member | Role |
|---|---|
| Abdul Wafi Mohd Fazeli | Project Leader and Market Potential Lead |
| Nurul Insyirah Arissa Ismail | UI/UX Designer and Requirements Lead |
| Muhammad Danish Fakrullah Rarsarji | Research and Problem Statement Lead |
| Pavan Vikram Vikraman | Project Objectives Lead |
| Muhammad Haziq Hakim Azreen | Scope and Target User Analyst |
| Amni Bahiah Ahmad Tarmizi | Team Management and Documentation Lead |

**Supervisor:** Mohd Haziq Asyraff Razali

**Future work:** support for multiple universities (selectable campus), tenancy agreement support, and other payment providers such as Touch 'n Go eWallet.

---

## Reference

NestFinder: A Mobile Application for Room and House Rental for University Students, Applied Information Technology and Computer Science (AITCS), UTHM Publisher.