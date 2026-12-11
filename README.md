# StudyRace (AuraFrameStudio)

StudyRace is a calm, cute SwiftUI study-motivation app where you track focus time, race friends on leaderboards, and earn beautiful rank medals.

> Working name in code: **StudyRace**. Cute name idea for the store: **StudySprout**.

## What’s included

- Native SwiftUI app (iOS 17+, Swift 5.9+) with MVVM and `@Observable`
- Calm Liquid Glass-inspired UI (real iOS 26 glass APIs used when available, with material fallback on iOS 17–25)
- Study timers: Stopwatch, Focus Timer, Pomodoro
- Local-first session saving with SwiftData + optional Supabase sync
- Friends, race leaderboard (Daily/Weekly/Monthly/All-Time), race track, nudges
- Hourly rank medals (Bronze → Legend) drawn fully in SwiftUI
- Demo Mode with realistic fake data (on by default until Supabase keys are added)
- Aura Frame Studio splash/loading screen (shows on every cold start)
- GitHub Actions workflow that builds an unsigned IPA (no Mac/Xcode required)

## Project structure

```text
.github/workflows/build-ipa.yml   # GitHub Actions IPA build
project.yml                       # XcodeGen project spec
supabase/schema.sql               # Supabase tables, RLS, views, triggers
StudyRace/
  App/                            # App entry + root/tab navigation
  Assets.xcassets/                # App icon, accent color, AuraLogo imageset
  Core/
    Design/                       # Design system, mascot, haptics
    Models/                       # App models + SwiftData local session
    Services/                     # Config, app state, persistence, notifications, Supabase
  Features/
    Splash/                       # Aura Frame Studio loading screen
    Onboarding/                   # Onboarding + email/password auth
    Home/                         # Home dashboard
    Timer/                        # Timer + session summary
    Leaderboard/                  # Race/leaderboard
    Friends/                      # Friends, requests, nudges
    Medals/                       # Medal grid + detail + celebration
    Profile/                      # Profile, charts, heatmap, settings, About
```

## 1) Supabase setup (optional, for live mode)

Demo Mode works without Supabase. To connect real backend:

1. Create a Supabase project at https://supabase.com.
2. Open **SQL Editor** in Supabase and run the full contents of [`supabase/schema.sql`](supabase/schema.sql).
3. In Supabase, go to **Project Settings > API** and copy:
   - **Project URL**
   - **anon public** key
4. Paste them into [`StudyRace/Core/Services/Config.swift`](StudyRace/Core/Services/Config.swift):

   ```swift
   static let supabaseURL = "https://YOUR_PROJECT_ID.supabase.co"
   static let supabaseAnonKey = "YOUR_SUPABASE_ANON_KEY"
   ```

5. When both values are real (not placeholders), Demo Mode turns off automatically.

### Supabase notes
- The schema includes tables, RLS policies, leaderboard views, streak/total-hour functions, and a trigger to create a profile on signup.
- Realtime publication is enabled for `study_sessions`, `live_status`, `nudges`, and `friendships`.
- The app uses email + password auth (no Apple Sign-In / no push entitlements for sideload builds).

## 2) Add the Aura logo PNG (optional but recommended)

The splash screen already draws the Aura Frame Studio logo in SwiftUI. To use your real PNG logo instead:

1. Put your logo file at:
   `StudyRace/Assets.xcassets/AuraLogo.imageset/`
2. Name it `AuraLogo.png` (or add @2x/@3x variants) and update `Contents.json` in that folder to reference the filename.
   - The empty imageset is already created for you.
3. If `AuraLogo` exists, the app shows it. If not, it shows the built-in SwiftUI logo.

## 3) Build the IPA with GitHub Actions (no Xcode / no Mac)

This project uses **XcodeGen** (`project.yml`) and a GitHub Actions workflow (`.github/workflows/build-ipa.yml`).

### Steps

1. Create a new GitHub repository (on GitHub).
2. Upload this whole project folder to the repo (or push with Git) and make sure the default branch is `main`.
   - Important files to include: `project.yml`, `.github/workflows/build-ipa.yml`, `StudyRace/`, `supabase/`.
3. Push to `main` (or open the Actions tab and run the workflow manually with **Run workflow**).
4. Open the **Actions** tab in GitHub, click the latest **Build IPA** run, and wait for it to turn green.
5. When it finishes, scroll to **Artifacts** and download **StudyRace-ipa**.
6. Unzip the artifact — you’ll get `StudyRace.ipa`.
7. Install `StudyRace.ipa` using **Sideloadly** or **AltStore**:
   - **Sideloadly (Windows/macOS):** open Sideloadly, connect your iPhone, drag in `StudyRace.ipa`, sign with your Apple ID, and install.
   - **AltStore:** install AltStore on your device, then open the IPA with AltStore to sideload it.
8. On iPhone, trust the developer profile if needed: **Settings > General > VPN & Device Management**.

### If the GitHub build fails

1. Open the failed run in **Actions**.
2. Click the red **Build unsigned app** step.
3. Copy the red error text (the lines around `error:`).
4. Send that error text back to the developer/AI to fix and push an update.

## 4) Run locally in Xcode (optional, if you have a Mac)

1. Install XcodeGen: `brew install xcodegen`
2. In the project folder, run: `xcodegen generate`
3. Open `StudyRace.xcodeproj` in Xcode.
4. Select the `StudyRace` scheme and an iPhone simulator (or your device).
5. Press **Run** (⌘R).

## Sideloading compatibility notes

- No paid Apple capabilities are required.
- **Not included** (because they need paid signing/entitlements): Sign in with Apple, Push Notifications (APNs), Live Activities / Dynamic Island.
- **Included:** local notifications for timer end (permission prompt).
- iOS 26 Liquid Glass APIs are guarded with `#if compiler(>=6.2)` + `@available` checks and fall back to materials on older SDKs/iOS versions.

## Demo Mode

- Demo Mode is **ON by default** until real Supabase keys are added in `Config.swift`.
- It includes a demo profile, realistic friends, fake study sessions, leaderboard/race data, and working local timers/medals.
- You can sign up/log in with any email/password in Demo Mode.

## Privacy / data behavior

- Study sessions are saved locally first (SwiftData).
- In live mode, sessions sync to Supabase (best-effort).
- Anti-cheat basics: sessions under 1 minute are not counted; sessions are capped at 12 hours; time counts only while a timer is actually running.

## App icon

The repo includes an `AppIcon.appiconset` placeholder. For a polished icon, add a 1024x1024 PNG to `StudyRace/Assets.xcassets/AppIcon.appiconset/` and reference it in `Contents.json`. Suggested concept: a soft glass medal/cloud on a lavender-to-mint gradient (matching the Aura/StudyRace calm style).

## License / credit

Still developing • AuraFrameStudio Creation
