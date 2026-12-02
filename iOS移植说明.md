# CheryLinker iOS 移植说明

把 [chery-linker](https://github.com/zyl2135938034-ops/chery-linker)（Kotlin + Jetpack Compose 的 Android 车控 App）用 **SwiftUI 原生重写**成 iOS 版本，接口链路、签名算法和车况解析逻辑全部沿用原项目，界面按 iOS 习惯重做。

- 已通过 Xcode 16.3 / iOS 18.4 SDK 编译（模拟器 + 真机 arm64 Release 均成功）
- 部署目标 iOS 16.0，支持 iPhone / iPad
- 产物：未签名 IPA（21 MB），以及完整可签名的 Xcode 工程

## 交付物

| 路径 | 说明 |
| --- | --- |
| `dist/CheryLinker-1.0.0-ios-unsigned.ipa` | 未签名安装包，需 TrollStore 或自签工具安装 |
| `CheryLinker-iOS/` | 完整 Xcode 工程（含 AppIcon、共享 Scheme） |
| `preview/` | 登录页、首页、设置页模拟器实拍截图 |

## 功能对照

| 能力 | Android 原版 | iOS 移植版 |
| --- | --- | --- |
| 手机号 + 短信验证码登录 | ✅ | ✅（含 60 秒倒计时、频率限制提示） |
| 登录态本地保存、免登录 | ✅ SharedPreferences | ✅ UserDefaults（App 沙盒内） |
| 用已存 uaaToken 静默续绑 | ✅ | ✅ |
| 车辆列表 / 默认车优先 | ✅ | ✅ |
| 实时车况（续航、电量、锁、胎压、里程、温度、位置） | ✅ | ✅ 同一套多候选字段解析 |
| 解锁 / 上锁 / 开后备箱 / 关后备箱 | ✅ | ✅ |
| 空调 / 鸣笛寻车 / 车窗通风 | ✅ | ✅ |
| 充电、一键备车占位提示 | ✅ | ✅ |
| 三套主视觉渐变配色 | ✅ | ✅ |
| 原始 JSON 调试面板 | ✅ | ✅（可复制） |
| 手动填写 Token / secretKey / VIN | ✅ | ✅ |
| 多车切换 | ✅ | ✅ |
| 下拉刷新 / 触感反馈 | — | ✅ iOS 补充 |
| 小米手表（Vela 快应用）+ 手势 | ✅ | ❌ 未移植（见下） |
| 桌面小组件 + 30 分钟后台刷新 | ✅ | ❌ 未移植（见下） |

## 安装方式

包是**未签名**的，三种装法等价，按手头条件选：

1. **TrollStore**：把 IPA 传到手机，分享/用 TrollStore 打开即装（限 TrollStore 支持的 iOS 版本）。
2. **Sideloadly / AltStore**：用免费 Apple ID 重签安装，7 天需续签；也可以在 Sideloadly 里改成自己的 Bundle ID。
3. **Xcode 真机**：打开 `CheryLinker-iOS/CheryLinker.xcodeproj`，在 Signing & Capabilities 里选自己的 Team（免费账号即可），改一个唯一 Bundle ID 后直接 Run。

安装后打开 App：手机号 → 获取验证码 → 填码登录，会自动换 NTSP token、拉车辆列表并读取车况。桌面图标名为「奇瑞车控」。

## 实现要点

- **签名**：CryptoKit `HMAC<SHA256>`，body 按 key 升序拼 `k=v`，追加 `secretKey / nonce / timestamp / x-App-Id=chery`，Base64 后转大写。已用固定输入和 Python 参考实现逐字节比对，输出完全一致。
- **网络**：`URLSession` + async/await，全部 HTTPS，无需 ATS 例外；`Authorization` 在车况/车控请求里直接放 NTSP token，不带 `Bearer`。
- **解析**：`VehicleParser` 完整移植原版的多候选字段名 + 归一化模糊匹配（含 `doorLock` 0/1 语义、`65535` 油量哨兵值、续航回退相加）。
- **车控节奏**：下发成功后等 4 秒再刷新一次车况，和原版一致；`A00079` 只表示云端已受理。
- **凭据存储**：只写 App 沙盒的 UserDefaults，不经过任何第三方服务器。如需更高强度可后续换 Keychain。

## 没移植的部分和原因

- **小米手表端**：依赖小米穿戴 SDK 的消息通道，iOS 上没有对应能力；「手势映射」「观看模式」一并取消。
- **桌面小组件 + 30 分钟刷新**：WidgetKit 需要 App Group 才能在组件和主 App 间共享车况，而 App Group 必须由开发者证书签名。侧载/免费账号签名拿不到这个 entitlement，做出来组件也读不到数据，所以这一版没有塞进去。如果有付费开发者账号，可以再补一个 Widget Extension。
- **后台常驻**：iOS 不允许 Android 那样长期前台服务。当前逻辑是打开 App、下拉刷新、下发指令后刷新；后续可加 `BGAppRefreshTask`，但系统调度不保证准时。

## 已知限制与风险

- 接口全部来自官方 App 逆向，奇瑞改后端就可能失效；频繁轮询有风控风险，当前只在打开页面、手动刷新、下发车控后请求。
- 只支持验证码登录，密码登录的加密方式原项目也没逆出来。
- 同号码验证码 1 小时最多 3 条，超限的提示已做中文映射。
- 车控返回成功 ≠ 车辆已执行，以实车状态为准；请只在本人有权控制的车辆上使用。
- 本项目为非官方个人工具，与奇瑞汽车无关。

## 后续可加

- WidgetKit 小组件（需要付费开发者账号的 App Group）
- Face ID / 锁屏确认后再解锁车门
- App Intents，让「嘿 Siri，锁车」直接调用
- Keychain 存储凭据 + 自动刷新 NTSP token
