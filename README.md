# Pulse 🔵

A hyper-local, BLE-powered social discovery app built with Flutter and Supabase.
Find people around you in real-time — no friend requests, no searching.

## Tech Stack

- Flutter — Android + iOS
- Supabase — Auth (Google OAuth), Postgres, Realtime, Storage
- flutter_dotenv — Local env loading for Supabase credentials
- app_links — OAuth callback handling for mobile deep links
- Riverpod (code-gen) — State management
- flutter_blue_plus — BLE scanning
- flutter_ble_peripheral — BLE advertising
- go_router — Navigation

## Features

- BLE Radar — Full-screen sonar radar with proximity rings and live nearby users
- Local Forums — Discord-lite chat rooms visible only within BLE range
- Ghost Mode — Go invisible instantly, stop broadcasting
- Verified Communities — Admin-approved forums get a verified badge
- Admin Dashboard — Moderation panel locked to admin UID

## Getting Started

### Prerequisites

- Flutter SDK (stable channel)
- A Supabase project (free tier)
- Google OAuth credentials configured in Supabase Auth

### Setup

1. Clone the repo
2. Run: flutter pub get
3. Create a .env file in the project root with your Supabase credentials:
   ```
   SUPABASE_URL=your_supabase_url
   SUPABASE_ANON_KEY=your_supabase_anon_key
   ```
   The app reads these values at startup, and the file is ignored by git.
4. Run the SQL schema in your Supabase SQL Editor
5. Create two public Storage buckets: profile_photos and forum_images
6. Enable Google provider in Supabase Auth dashboard
7. Make sure the mobile deep link callback is configured as `com.pulse://login-callback`
8. Run: flutter pub run build_runner build --delete-conflicting-outputs
9. Run: flutter run

## Project Structure

```
lib/
   app/ Router, theme, root widget
   core/ Supabase client, constants
   features/
      auth/ Google OAuth, onboarding
      radar/ BLE engine, sonar UI
      forums/ Local chat rooms
      profile/ User profile, settings
      admin/ Admin dashboard
   shared/ Reusable widgets
```

## Budget

Zero rupees. Entirely free tier.

## License

Private project. All rights reserved.
