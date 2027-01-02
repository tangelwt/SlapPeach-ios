# Trust Me for iOS

Native iOS dating app. Adults 18+ only.

## Open the app

1. Open `TrustMe.xcodeproj` in Xcode 26 or later.
2. Choose an iPhone simulator running iOS 26 or later.
3. Run the TrustMe scheme.

The simulator Debug build talks to a local API at `http://127.0.0.1:8787`. Phone and Release builds use `https://slappeach.dyxyz.top`.

If you regenerate the Xcode project:

```bash
xcodegen generate
```

## What the app includes

Sign up and sign in, 18+ age gate, voice intros, profile photos, swipe discovery, prompt answers in revealed profile details, likes you, match, chat, preferences, unmatch, block, report, the nightly local hour, and diamond-paid preference match （爱好对对碰）.

Haptics: slapping someone away plays a short tap. A successful match plays the peach jelly pattern. The iOS Simulator does not play these vibrations; a physical iPhone does. The app UI is Simplified Chinese.

## Peach Town / 桃子小镇

服务端开启内测后，符合条件的账号可从 M ass → 空间全屏登岛。进入公共岛后自动同屏，点左上角可切换单人模式。建造和街区不共享角色。iOS 的 `TrustMe/PeachIsland.html` 与后端内置网页保持一致。WebKit 经 App 获取短期单次凭证，通过后端同域的 WebSocket 同步虚拟角色，不使用手机定位。更新和部署见[施工说明](https://github.com/tangelwt/SlapPeach-backpack/blob/main/peach-town/README.md)。

## TestFlight

Internal TestFlight packaging runs in GitHub Actions (`TrustMe iOS`
workflow, internal only). One-time App Store Connect and signing setup,
plus the backend URL a phone build needs, is documented in
[TESTFLIGHT.md](TESTFLIGHT.md).

## Peach Drop and 24-hour Pass

Tonight opens the live Peach Drop flow. Consent is saved per account. Back and swipe-to-dismiss keep both consent and published recordings. The menu offers explicit revocation. Withdrawing today's bottle frees its slot for a new recording. Members can report and block from the listening card.

The simulated pass lives under Me → Love Match. The archived Peach Lab preview and sample audio are excluded from both Xcode and XcodeGen targets. The bottle and ticket artwork in the asset catalog comes from the original Lab SVGs.

See the [server guide](https://github.com/tangelwt/SlapPeach-backpack/blob/main/PEACH-LAB.md) for eligibility and rollout.
