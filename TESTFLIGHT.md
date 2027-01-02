# TrustMe 打包到手机（内部 TestFlight）

流程已搭好：GitHub Actions `TrustMe iOS` workflow 从 `main` 打包、上传 App Store Connect，并自动分发到内部测试组。上传固定为 internal-only，**不会提交 App Store 审核**。

Bundle ID：`app.trustme.TrustMe`，当前版本 `1.0 (1)`，iOS 26+。

还差账号持有人才能做的几项，做完就能打第一包。

## 1. Apple 开发者后台

1. 在 [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) 注册 App ID：`app.trustme.TrustMe`。这个 App 目前不用推送等能力，不用勾额外 capability。
2. 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 新建 App，选上面的 Bundle ID（名称如被占用换一个，SKU 自拟，如 `trustme-ios-001`）。
3. 在该 App 的 TestFlight 页建内部测试组（如 `TrustMe Internal`），把自己加进去；有自动分发选项就打开。

## 2. 签名材料

- **分发证书**：和 Velora 同一个开发者团队的话，可以复用同一张 Apple Distribution 证书的 `.p12` 和它的密码；没有就新建一张并导出 `.p12`。
- **描述文件**：不用手动出。只要 App ID 已注册、团队里有一张有效的 Apple Distribution 证书，CI 会用 ASC API 密钥自动查找或创建 `app.trustme.TrustMe` 的 App Store 描述文件。
- **App Store Connect API 密钥**：同团队可以复用 Velora 那把（`.p8` + Key ID + Issuer ID），前提是手里还有原文件；没有就在 App Store Connect「用户和访问 → 集成」新建，角色 App Manager 或以上。

## 3. GitHub Secrets

在 `tangelwt/Trust-me-ios` 仓库 **Settings → Secrets and variables → Actions** 添加。注意：Velora 仓库里的 Secret 值读不出来、复制不过去，必须在这里重新填一遍。不要把这些值发到聊天里。

| 名称 | 内容 |
| --- | --- |
| `IOS_DISTRIBUTION_P12_BASE64` | `.p12` 文件的 base64：`base64 -i cert.p12 \| pbcopy` |
| `IOS_DISTRIBUTION_P12_PASSWORD` | 导出 `.p12` 时设的密码 |
| `IOS_PROVISIONING_PROFILE_BASE64` | 可选。`.mobileprovision` 的 base64；不填则 CI 用 ASC API 自动查找/创建描述文件 |
| `ASC_KEY_P8` | `.p8` 文件全文（含 `-----BEGIN PRIVATE KEY-----` 首尾行） |
| `ASC_KEY_ID` | API 密钥的 Key ID |
| `ASC_ISSUER_ID` | Issuer ID |
| `TRUSTME_TESTFLIGHT_TESTER_SHA256` | 可选。测试者邮箱小写去空格后的 sha256；填了只分发到含该测试者的内部组，不填分发到全部内部组 |

描述文件三个选项任选其一：填 `IOS_PROVISIONING_PROFILE_BASE64`、在 Variables 里填 `IOS_PROVISIONING_PROFILE_ID`，或者两个都不填（推荐），CI 用 ASC API 密钥自动查找/创建。

## 4. 后端地址（重要）

模拟器 Debug 连本地后端 `http://127.0.0.1:8787`。手机和 Release 默认连 `https://slappeach.dyxyz.top`。若要改打包地址，把 HTTPS 地址填进 workflow 的 `api_base_url`，CI 会写进包里并校验。不填则保持 `https://slappeach.dyxyz.top`。

## 5. 打包

GitHub 仓库 **Actions → TrustMe iOS → Run workflow**：

- 只验编译：`compile_only = true`
- 打内部版：`upload_testflight = true`，填 `marketing_version`、`build_number`（每次上传构建号要递增）、`api_base_url`，runner 默认 `macos-26-intel`，排不到可换 `macos-26`
- 已上传但没分发：`distribute_existing_internal = true`，填同一版本号和构建号，不用重打

本地工程保持签名关闭，模拟器照常跑；CI 打包时才临时切手动分发签名，不影响本地。
