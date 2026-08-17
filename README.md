# VitalEdge

Camera-based training readiness for iPhone. A 30-second front-camera scan (Presage SmartSpectra) reads heart rate, HRV and breathing; VitalEdge scores your recovery against a personal baseline, blends in Apple Health context, and recommends how hard to train today.

## Screenshots

| Today | Apple Health | Settings |
|---|---|---|
| ![Today](Screenshots/03-today.png) | ![Onboarding](Screenshots/02-onboarding-health.png) | ![Settings](Screenshots/04-settings.png) |

| Onboarding | History |
|---|---|
| ![Onboarding](Screenshots/01-onboarding.png) | ![History](Screenshots/05-history.png) |

## Features

- **30-second vital scan** — heart rate, HRV (RMSSD) and breathing rate from the front camera via the Presage SmartSpectra SDK, with live alignment guidance.
- **Personal baseline** — after 3 calibration scans, readiness is scored against your own 14-day rolling norms instead of population averages.
- **Apple Health blending** — last night's sleep, overnight HRV vs baseline, resting heart rate and recent workout load adjust the readiness score by up to ±15 points, with a transparent per-factor breakdown.
- **Training plan** — rule-based daily recommendation with effort slider, plus optional AI insights (Gemini via Firebase AI Logic).
- **History** — 14-day trend chart with average line, weekly grouping, and per-scan detail including the Health context captured at scan time.
- **Write-back** — optionally saves each scan's heart and breathing rate to Apple Health.

## Setup

1. Open `VitalEdge2.xcodeproj` (Xcode 26+, iOS 26 deployment target).
2. Add your own service configs (git-ignored):
   - `VitalEdge2/GoogleService-Info.plist` — Firebase project (for AI Insights).
   - `VitalEdge2/PresageService-Info.plist` — Presage API key, or paste a key in-app under Settings.
3. Build and run. On the simulator, use Settings → "Seed sample Health data" (debug builds) to populate the Apple Health tiles.

## Architecture

SwiftUI + `@Observable`, MainActor-isolated by default (Swift approachable concurrency). Scans persist locally via `UserDefaults` JSON; no accounts, no backend. HealthKit reads run through modern async query descriptors with windows clipped to "last night" and baselines that exclude the night being scored.
