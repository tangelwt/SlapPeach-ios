# Trust Me for iOS

Native iOS dating app. Adults 18+ only.

## Open the app

1. Open `TrustMe.xcodeproj` in Xcode 26 or later.
2. Choose an iPhone simulator running iOS 26 or later.
3. Run the TrustMe scheme.

The simulator talks to a local API at `http://127.0.0.1:8787`.

If you regenerate the Xcode project:

```bash
xcodegen generate
```

## What the app includes

Sign up and sign in, 18+ age gate, voice intros, profile photos and prompts, swipe discovery, prompt likes with comments, likes you, match, chat, preferences, unmatch, block, report, the nightly local hour, and diamond-paid preference match （爱好对对碰）.

Haptics: slapping someone away plays a short tap. A successful match plays the peach jelly pattern. The iOS Simulator does not play these vibrations; a physical iPhone does. The app UI is Simplified Chinese.

## TestFlight

Internal TestFlight packaging runs in GitHub Actions (`TrustMe iOS`
workflow, internal only). One-time App Store Connect and signing setup,
plus the backend URL a phone build needs, is documented in
[TESTFLIGHT.md](TESTFLIGHT.md).
