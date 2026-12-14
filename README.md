# StudyRace

**Focus together. Grow gently.**

StudyRace is a calm study companion for iPhone. Track focused hours with stopwatch, focus and Pomodoro timers, earn medals as your hours grow, race friends and the global community on server-calculated leaderboards, and meet other studiers in six realtime study rooms.

Built with SwiftUI and Supabase. No demo data and no fake accounts: every profile, session, message and medal is real.

---

## What's inside

| Area | Details |
| --- | --- |
| Focus timers | Stopwatch, focus countdown and Pomodoro with breaks, pause/resume, end-and-save, local completion notifications and offline-first session saving. |
| Medals | Bronze → Silver → Gold → Platinum → Diamond → Master → Legend. One clipped medal face, two-tone ribbon, diagonal shine, hour medals, drag-to-tilt detail. |
| Leaderboards | Friends and Global scopes, daily / weekly / monthly / all-time periods calculated server-side in the viewer's timezone. |
| Friends | Username search, requests, presence, weekly totals and study nudges. |
| Chat | Six study rooms, realtime messages, replies, reports, soft deletes, pagination, unread counts, blocking and per-message profiles. |
| Versions | Latest/minimum version checks, optional update sheet, force-update block, announcements inbox and admin publishing. |
| Settings | Appearance, leaderboard visibility, notifications, daily reminder, blocked users, privacy, terms, account deletion and logout. |
| Offline | Sessions save to SwiftData first and sync to Supabase when the connection returns. |

---

## Requirements

- macOS with **Xcode 26** or newer (deployment target is iOS 17, so the app runs on iOS 17+).
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- A [Supabase](https://supabase.com) project.
- Optional: Python 3 with Pillow to regenerate the app icon.

---

## 1. Create the Supabase backend

1. Create a new Supabase project and wait for it to finish provisioning.
2. Open **SQL Editor → New query**.
3. Paste the entire contents of [`supabase/schema.sql`](supabase/schema.sql) and run it once.

The script creates every table, index, constraint, RLS policy, trigger, RPC, realtime publication entry, six study rooms and the initial `1.0.0` version row. It is safe to run again.

It creates:

- `profiles`, `subjects`, `study_sessions`
- `friendships`, `live_status`, `nudges`
- `channels`, `messages`, `last_read`, `blocks`, `message_reports`
- `announcements`, `app_versions`
- `get_leaderboard(scope, period)`, `get_profile_stats(user_id)`, `delete_my_account()`
- a new-user trigger that creates a profile, live-status row and six starter subjects
- row-level security for every table

### Email authentication

1. Go to **Authentication → Providers → Email** and keep Email enabled.
2. For a quick test, disable **Confirm email**. For production, keep it enabled and configure your SMTP provider under **Authentication → Emails**.
3. Go to **Authentication → URL Configuration**.
   - Set **Site URL** to an online URL (not `localhost`). For this app-only setup you can use `https://hesrfdvnmpczmtapypeg.supabase.co`.
   - Under **Redirect URLs**, add `studyrace://auth-callback` and remove any `http://localhost...` entries.
   - StudyRace sends password-reset emails with `redirectTo = studyrace://auth-callback`, so the reset link opens the app and shows the “Choose a new password” screen.

### Make yourself an admin

After you create your account in the app, run this once in the SQL editor:

```sql
update public.profiles
set is_admin = true
where lower(username) = lower('YOUR_USERNAME');
```

Sign out and back in. The **Admin** row appears in Profile.

---

## 2. Connect the app

The project credentials live in [`StudyRace/Core/Config.swift`](StudyRace/Core/Config.swift):

```swift
static let supabaseURL = "https://YOUR_PROJECT.supabase.co"
static let supabaseAnonKey = "YOUR_ANON_KEY"
```

Use the **publishable** (or legacy **anon public**) key from **Project Settings → API keys**. Only client-safe keys belong in the app: Row Level Security protects every table. Never add the `service_role` or `sb_secret_…` key to the app or commit it.

This checkout is already connected to its Supabase project. Server-side credentials (including the secret key and JWKS URL) live in `supabase/.env.local`, which is gitignored; use it only for SQL/admin tooling.

If the placeholders are ever restored, StudyRace shows a friendly setup screen instead of pretending to have data.

---

## 3. Generate and run

```bash
xcodegen generate
open StudyRace.xcodeproj
```

In Xcode:

1. Select the **StudyRace** target → **Signing & Capabilities**.
2. Choose your team and, if needed, change the bundle identifier from `com.nexora.studyrace`.
3. Select an iPhone simulator or device and run.

Portrait orientation, background fetch and the background-refresh identifier (`com.nexora.studyrace.refresh`) are already configured in `project.yml` and `StudyRace/Support/Info.plist`.

### Build from the command line

```bash
xcodebuild \
  -project StudyRace.xcodeproj \
  -scheme StudyRace \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  build
```

---

## 4. How the pieces work

### Sessions and offline sync

`TimerViewModel` keeps time from dates (not tick counters), so pausing and returning from the background stays accurate. Completed sessions are inserted into the local SwiftData store first, then uploaded. Failed uploads show **Offline - will sync** and are retried when the app becomes active, when you pull to refresh, or during a background refresh.

### Leaderboards

Nothing is ranked on the device. `get_leaderboard` reads the caller's timezone from `profiles.timezone`, calculates the period start on the server, filters visible profiles, sums `study_sessions.duration_seconds` and returns positions. Global mode only includes profiles with **Show on leaderboard** enabled. Friends mode includes you and your accepted friends.

### Realtime

Supabase Realtime broadcasts changes for `study_sessions`, `live_status`, `messages`, `announcements`, `app_versions` and `friendships`. StudyRace subscribes once per foreground session and tears the subscription down when sent to the background.

### Version and announcement checks

On launch, on foreground and during background refresh the app fetches the newest `app_versions` row:

- **Update available** → a dismissible sheet and a red Profile badge.
- **Force update** or installed version below `min_version` → blocking update screen.
- **Announcements** → inbox with an unread count and a local notification when a new announcement arrives.

There is no APNs dependency. Notifications are local and scheduled only after the user opts in.

### Background refresh

`BGAppRefreshTask` with identifier `com.nexora.studyrace.refresh` syncs offline sessions, checks versions and refreshes announcements. iOS decides the actual schedule; the app requests a run roughly every 15 minutes.

You can simulate a run in Xcode's debugger:

```
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.nexora.studyrace.refresh"]
```

---

## 5. Publishing an update

1. Bump the version in `project.yml`:

   ```yaml
   MARKETING_VERSION: "1.1.0"
   CURRENT_PROJECT_VERSION: "2"
   ```

2. Build and upload the archive to App Store Connect.
3. In StudyRace, open **Profile → Admin → App version** and publish the new version row (latest version, minimum supported version, release notes, download URL, force-update flag). Alternatively insert it with SQL:

   ```sql
   insert into public.app_versions
     (latest_version, min_version, release_notes, download_url, force_update)
   values
     ('1.1.0', '1.0.0', 'What changed…', 'https://apps.apple.com/app/id0000000000', false);
   ```

4. Post an announcement from the same admin screen if the update needs a note in the inbox.

### GitHub release workflow

`.github/workflows/build-ipa.yml`:

- builds on `macos-26`, with an automatic `macos-latest` fallback job;
- selects the newest installed Xcode 26;
- runs XcodeGen and builds an unsigned IPA;
- uploads the IPA as a workflow artifact on every push;
- on a `v*` tag, publishes a GitHub Release with the IPA attached.

```bash
git tag v1.0.0
git push origin v1.0.0
```

The workflow only produces an unsigned development IPA. App Store distribution still requires a signed archive from Xcode or a signed CI pipeline with your certificates.

### App icon

```bash
python3 tools/make_icon.py
```

The script draws a 1024×1024 medal icon with Pillow and falls back to a SwiftUI `ImageRenderer` script if Pillow is unavailable. The output replaces `StudyRace/Assets.xcassets/AppIcon.appiconset/AppIcon.png`.

---

## 6. Troubleshooting

| Symptom | Fix |
| --- | --- |
| App shows **Connect StudyRace to Supabase** | Replace both placeholders in `Core/Config.swift`; the URL must start with `https://`. |
| Sign-up succeeds but sign-in says email is not confirmed | Turn off **Confirm email** for development, or click the link sent by Supabase. |
| No profiles in search or leaderboard | Check that `schema.sql` ran without errors and that you are signed in. Global requires **Show on leaderboard**. |
| Chat is empty | Confirm the `channels` rows exist. Re-running the schema restores the six seeded rooms. |
| Realtime does not update | Check **Database → Replication** for the six published tables and ensure the app was foregrounded after sign-in. |
| Background refresh never runs | Background tasks are discretionary. Verify `BGTaskSchedulerPermittedIdentifiers` and `UIBackgroundModes` exist in the built Info.plist. |
| Notifications do not appear | Allow notifications in iOS Settings. The app asks gently after sign-in and never requests permission automatically. |
| Build fails on an older Xcode | Use Xcode 26+. Supabase Swift and the iOS 26 glass code require a current toolchain. |
| `xcodegen: command not found` | `brew install xcodegen`, then run `xcodegen generate` in the folder containing `project.yml`. |
| Account deletion fails | Make sure `delete_my_account()` exists and the SQL editor shows no function permission errors. |

---

## 7. Privacy in one paragraph

StudyRace stores your email for authentication, plus your username, display name, avatar choice, timezone, weekly goal, study sessions and chat messages. Email is never shown to other users. Friends see your weekly totals and live status. The global leaderboard only shows you if you enable **Show on leaderboard**. Blocks hide messages locally and are stored on your account. Deleting your account removes your profile and all related rows through cascading foreign keys.

Read the in-app **Privacy Policy** and **Terms of Service** for the full text.

---

## Project layout

```
StudyRace/
  App/                 App entry point, background refresh, root + tab bar
  Core/
    Config.swift       Supabase URL/key + app rules
    Models/            Codable models and local SwiftData session
    Services/          Supabase, app state, persistence, notifications
    Design/            Theme, liquid glass, medals, mascot, haptics
  Features/
    Home, Timer, Leaderboard, Chat, Friends,
    Profile, Medals, Onboarding, Announcements,
    Admin, Splash
  Support/Info.plist   Portrait lock, background fetch, BGTask identifier
  Assets.xcassets      App icon, accent colour, logo
supabase/schema.sql    Complete, re-runnable backend
tools/make_icon.py     1024×1024 icon generator
.github/workflows/     Unsigned IPA + tagged GitHub release
project.yml            XcodeGen project definition
```

---

Still developing — **AuraFrameStudio Creation**.
