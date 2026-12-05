# CINESOCIAL — Cinema Social Network & Interactive 3D Theatre Booking App

**CineSocial** is a full-stack **Flutter + Firebase + Three.js** mobile application combining a social media platform for movie lovers with an **interactive 3D cinema hall seat-booking experience**. Users can explore Industry Buzz, Box Office trackers, Live Events, Direct Messages, Movie Details with live trailer audio, and preview their exact viewing angle from any seat inside a real-time 3D WebGL theatre before booking.

---

## App Screenshots

### Social Feed, Cinema Point, Movie Details & Live DMs

| Home Feed & Industry Buzz | Virtual Cinema Point | Movie Details & Trailer | Direct Messages |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/home_feed.jpg" width="210" /> | <img src="docs/screenshots/cinema_point.jpg" width="210" /> | <img src="docs/screenshots/movie_details.jpg" width="210" /> | <img src="docs/screenshots/direct_messages.jpg" width="210" /> |

### Interactive 3D Theatre & Seat POV (Three.js + WebView)

| 3D Hall Overview & Best Seats | Seat POV — Lights On | Seat POV — Lights Off (Screen Bounce) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/theatre_3d_overview.jpg" width="280" /> | <img src="docs/screenshots/theatre_3d_lights_on_pov.jpg" width="280" /> | <img src="docs/screenshots/theatre_3d_lights_off_pov.jpg" width="280" /> |

---

## Key Features

### 1. Interactive 3D Theatre Seat Selection (`Theatre3DView`)
- **Real-Time WebGL Auditorium (Three.js r128)**: Built inside `WebViewWidget` with bidirectional `FlutterBridge` JS-to-Dart sync (`lib/features/booking/ticket_booking/theatre_3d_view.dart`).
- **Realistic Cinema Architecture**:
  - Matte acoustic taupe walls with full-height diagonal zig-zag white LED light strips & recessed ceiling downlights.
  - Woven geometric diamond-trellis cinema carpet extending all the way to the curved 70mm IMAX screen, plus carpeted aisle stairs and warm amber walkway LEDs on every row.
  - Wall-mounted surround-sound speakers, rear projector booth window, and glowing green `EXIT` board.
- **216 Sculpted 3D Seats at 60 FPS**: Beveled `ExtrudeGeometry` cushions, contoured backrests, bolsters, headrests, and `THREE.InstancedMesh` hardware (pedestal bases, armrests, cup holders) for fast mobile performance.
- **Sit-in-Seat 360° POV & Lights Toggle**:
  - Tap any seat in 3D (or 2D map) to select/deselect and jump into eye-level **Sit in Seat POV** with full 360° look-around while a trailer plays on the curved screen.
  - **Lights On / Lights Off**: Dimming the hall switches to real-time screen-bounce lighting sampled from the playing trailer video.
  - **Sound On / Muted**: Unmuted trailer audio on Android WebView without playback stalls.
  - **Best Seats Highlight**: One-time guided intro overlay (`BestSeatsIntroOverlay`) + HUD toggle highlighting optimal center-view seats in electric sapphire blue.
  - **Vertical & Horizontal 3D View**: Dedicated portrait/landscape orientation support exclusively for 3D theatre viewing.

### 2. Cinema Point & Ticket Booking Flow
- Showtime selection, 3D/2D dual seat map (`Standard`, `Premium`, `Recliner`, `Best Seats`), booking summary, confirmation, and **My Tickets** pass screen (`lib/features/booking/ticket_booking/`).

### 3. Social Feed, Industry Buzz & Box Office
- **Home Feed (`home_screen_v2.dart`)**: Live trailer carousel, **Industry Buzz** category filters (`All`, `Breaking`, `Box Office`, `Casting`, `Exclusive`), interactive Buzz details, and live **Box Office Collections** tracker.
- **Director's Cut & Theatre Responses**: Rich community reviews, polls, and creator posts (`lib/features/social/`).

### 4. Real-Time Direct Messages & Live Events
- **Direct Messages (`direct_messages_screen.dart`, `chat_thread_screen.dart`)**: Primary & Request chat tabs backed by `FirebaseChatService`.
- **Live Events (`live_events_screen.dart`, `go_live_screen.dart`)**: Audio/trailer launches and live stream viewer.

### 5. Cinematic Splash, Onboarding & Auth
- **Splash Screen (`splash_screen.dart`)**: Animated `Cinzel` `CINESOCIAL` title with floating Orchid (`#AF69EE`) bokeh particles and `DOLBY DIGITAL · 70 MM` loader.
- **Intro & Auth (`intro_achievements_screen.dart`, `login_screen.dart`)**: 3-world onboarding showcase, Firebase Auth (`CREATE ACCOUNT` & `SIGN IN`), and actor/director bento backdrop.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework** | Flutter (Dart 3) |
| **3D Engine** | Three.js (r128 WebGL) via `webview_flutter` & `webview_flutter_android` |
| **Backend & Auth** | Firebase Auth, Cloud Firestore, Firebase Storage, Firebase Messaging |
| **State & Storage** | `shared_preferences`, `ChangeNotifier` / service layer |
| **UI & Media** | `google_fonts`, `video_player`, `cached_network_image`, `lottie` |

---

## Project Structure

```text
lib/
├── core/                         # App config, theme provider, activity notifiers, utils
├── features/
│   ├── auth/                     # Login, signup, profile setup
│   ├── booking/ticket_booking/   # 3D Three.js theatre, 2D seat map, best seats, tickets
│   ├── feed/                     # Home feed, cinema feed, search
│   ├── live/                     # Live events & streaming screens
│   ├── movies/                   # Movie details, box office, genres, quiz game
│   ├── profile/                  # User profile & activity
│   ├── social/                   # Direct messages, chat threads, reviews, Director's Cut
│   └── splash/                   # Animated 70mm splash screen
├── l10n/                         # Localization (English & Telugu)
├── services/                     # Firebase chat, notifications, deep links, cache
└── widgets/                      # Reusable glass cards, video player, share sheets
```

---

## Getting Started

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```
2. **Verify analyzer**:
   ```bash
   dart analyze
   ```
3. **Run on Android / iOS**:
   ```bash
   flutter run
   ```
