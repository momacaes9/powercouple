# 💙🩷 PowerCouple

**Lock in & love it.** Your workouts and your person's, side by side: streaks, weekly distance, challenges and quick nudges. All black, built in SwiftUI.

- **Data:** Strava, Garmin and Apple Watch, read from Apple Health. No Strava API key needed.
- **Any couple, any crew:** partners of any gender, friends, groups, polycules, or solo.
- **Widgets:** Home Screen (small and medium) and Lock Screen, showing your streak next to theirs.
- **Community:** 1000 km a year, a Christmas Lock-In and Summer 2027 Shape, ranked by anonymous nicknames.
- **Pro (US$19.99/month):** a personalized weekly plan and race predictions. Offer code `MONICA` makes it free.
- **Private by design:** there is no server. Crews live in iCloud. Chat has report, block and a contact filter. Ages 13+.

| Folder | What |
|---|---|
| `ios/` | SwiftUI app, widget extension, `PowerCoupleCore` with tests |
| `web/` | Landing page, **web app** (`/app`) and Privacy Policy/Terms (US + Brazil) |
| `api/` | Vercel functions: crews, invites, messages (private Blob store), Stripe Pro for the web |

## Run
```bash
brew install xcodegen
cd ios && xcodegen && open PowerCouple.xcodeproj   # ▶︎ on an iPhone simulator
swift test                                         # tests for the math, plan, age gate and chat filter
```
How to publish: [APP_STORE.md](APP_STORE.md) (PT).

## Web app (`/app`)
Same idea as the iPhone app, in any browser. You sync from Strava with a one-click bookmark or by pasting your training page (the same connection as the Strava auto-report dashboard). You invite your person with a private link and see each other's streaks, chat, and race the challenges.

On Vercel: **Storage → Create → Blob** (private), connected to this project. For Pro on the web, set `STRIPE_SECRET_KEY`, `STRIPE_PRICE_ID` and `STRIPE_WEBHOOK_SECRET`, and create the promotion code `MONICA` in Stripe.
