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

## Peach Town / 桃子小镇

[施工说明与接口草案](https://github.com/tangelwt/SlapPeach-backpack/blob/main/peach-town/README.md)保存在后端仓库。现在仅由 `TrustMe/MuseDatesView.swift` 的 `MassState.town` 读取可选状态。没有入口、额外请求或采集。后续从 My AI 私人住宅开始，先做主人独立授权和私宅预览，再评估开放广场。

## TestFlight

Internal TestFlight packaging runs in GitHub Actions (`TrustMe iOS`
workflow, internal only). One-time App Store Connect and signing setup,
plus the backend URL a phone build needs, is documented in
[TESTFLIGHT.md](TESTFLIGHT.md).

## Peach Lab · private product preview

Only testers with a nonempty `previewFeatures` field in their own profile see **Me → Preferences → Peach Lab**. The app loads `TrustMe/PeachLab/` from its bundle into an ephemeral web view. It passes the allowed sections and UI language only. The native recording bridge uses its own local recorder. No trial action sends messages, awards a badge, bills a user or writes to launch analytics. The two sound effects are synthetic examples.

- To inspect without building, run `python3 -m http.server 8090 --bind 127.0.0.1 --directory TrustMe/PeachLab`. Visit `http://127.0.0.1:8090/#features=drop,badge,plus&lang=en`. Remove the fragment for Chinese. Microphone capture requires a secure context such as localhost or HTTPS.
- With Playwright installed, run `node ci/peach-lab.cjs`. Set `CHROMIUM_PATH` to use an existing Chromium executable. The test uses fake microphone input on loopback. Verify interruption, permission refusal and replay separately on iPhone.
- See the [review plan and release gates](https://github.com/tangelwt/SlapPeach-backpack/blob/main/PEACH-LAB.md) for server settings and rollout.
