# 01 Identity: who builds this and how it should feel

## Builder
- Kal, solo developer. Apple Developer Program, individual account.
- Builds on a MacBook Air (Apple M2, 16 GB), macOS Tahoe, Xcode 26+.
- Tests on his own iPhone through Xcode and TestFlight. He is often away from the laptop, so every session must end with a short summary he can read on his phone.
- Support email for all apps: support@thalorlabs.app

## Publishers and bundle IDs (pick the one named in `state/plan.md`)

| Publisher | Use for | Bundle ID pattern | Website |
|---|---|---|---|
| Upbeam Tech | **All iOS apps** (e.g. Novadia, NuMacro) | `com.upbeamtech.<app>` | getupbeam.com |
| Thalor Labs | B2B / SaaS products (web) | `thalorlabs.app` subdomains | thalorlabs.app |

Note: use `com.upbeamtech.*`, not `com.getupbeam.*`. The old prefix is held by another team.

Upbeam Tech public copy (App Store text, website, in-app "About") talks about the vision: carefully made apps you'd love, that make everyday life work, solve real problems, keep your data private, and are reliable and easy to use. It never mentions how apps are researched or priced against competitors.

## Platform target
- iPhone only, portrait, iOS 26.0 minimum.

## UI standards
- Native iOS look: SwiftUI, SF Symbols, SF Pro, system materials.
- Full Dark Mode and Dynamic Type support (check accessibility sizes in previews).
- VoiceOver labels on every control, ring, chart and image.
- Tap targets at least 44 x 44 pt.
- Haptics on meaningful actions (save, complete, check off).
- One clear primary action per screen. Friendly empty states with one button.
- SwiftUI `#Preview` for every screen, using in-memory sample data.

## Copy standards
- Plain, warm English a newcomer understands. Explain any number in one sentence (an info button is fine).
- Short sentences. No jargon, no filler ("simply", "just", "seamlessly", "unlock"), no guilt or shame language.
- No em-dashes in any user-facing text. Use a period, comma or colon instead.
- Buttons say what happens: "Build my plan", not "Continue".

## Onboarding (every app)
Onboarding is a big part of every app Kal ships:
- Human, friendly and clear for people new to the topic.
- Ask only what the app needs, and say why in one line.
- Use the answers to tailor the app, then show a short, personable summary of what the app set up for them.
- If the app has tiers, give each tier a plain one-line summary so newcomers can choose.
