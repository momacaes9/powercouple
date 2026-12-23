# 💙🩷 PowerCouple

**Lock in together.** Your workouts and your person's, side by side: streaks, weekly distance, challenges and quick nudges. All black, built in SwiftUI.

- **Data:** Strava, Garmin and Apple Watch, read from Apple Health. No Strava API key needed.
- **Any couple, any crew:** partners of any gender, friends, groups, polycules, or solo.
- **Widgets:** Home Screen (small and medium) and Lock Screen, showing your streak next to theirs.
- **Community:** 1000 km a year, a Christmas Lock-In and Summer 2027 Shape, ranked by anonymous nicknames.
- **Pro (US$19.99/month):** a personalized weekly plan and race predictions. Offer code `MONICA` makes it free.
- **Private by design:** there is no server. Crews live in iCloud. Chat has report, block and a contact filter. Ages 13+.

| Folder | What |
|---|---|
| `ios/` | SwiftUI app, widget extension, `PowerCoupleCore` with tests |
| `web/` | Landing page and the Privacy Policy and Terms (US + Brazil), deployed on Vercel |

## Run
```bash
brew install xcodegen
cd ios && xcodegen && open PowerCouple.xcodeproj   # ▶︎ on an iPhone simulator
swift test                                         # tests for the math, plan, age gate and chat filter
```
How to publish: [APP_STORE.md](APP_STORE.md) (PT).
