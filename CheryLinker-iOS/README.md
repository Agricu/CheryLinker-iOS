# CheryLinker iOS

奇瑞车控的非官方 iOS 客户端，由 Android 版 `chery-linker` 用 SwiftUI 原生重写。

## 环境

- Xcode 16.3+，iOS 16.0 部署目标
- 无任何第三方依赖（网络用 URLSession，签名用 CryptoKit）

## 目录

```
CheryLinker/
├── CheryLinkerApp.swift      入口与登录态路由
├── AppViewModel.swift        登录/绑车/车况/车控状态机
├── Net/
│   ├── HTTP.swift            JSON 工具与 APIError
│   ├── UaaApi.swift          短信验证码、登录、车辆列表、NTSP token
│   └── CheryApi.swift        cloudrive 车况/车控、信封签名
├── Models/
│   ├── VehicleData.swift     统一车况模型
│   └── VehicleParser.swift   多候选字段解析
├── Data/AppConfig.swift      本机配置持久化
├── Support/Theme.swift       配色、渐变、格式化
└── Views/
    ├── LoginView.swift       手机号 + 验证码登录
    ├── HomeView.swift        首页框架、调试面板
    ├── Components.swift      主视觉卡片、仪表环、胎压、快捷操作、详情
    └── SettingsView.swift    账号、车辆、手动凭据、配色、退出
```

## 构建

```bash
# 模拟器调试
xcodebuild -project CheryLinker.xcodeproj -scheme CheryLinker \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' build

# 真机 Release（无签名，用于打侧载 IPA）
xcodebuild -project CheryLinker.xcodeproj -scheme CheryLinker \
  -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build

# 打包
mkdir -p Payload && cp -R CheryLinker.app Payload/
zip -qry CheryLinker.ipa Payload
```

## 真机签名

在 Xcode 的 Signing & Capabilities 里选自己的 Team，并把 `PRODUCT_BUNDLE_IDENTIFIER`（默认 `com.chery.linker.ios`）改成唯一值即可。免费账号 7 天有效期，TrollStore 安装则不需要签名。

## 接口摘要

车况与车控都走官方 App 实际使用的 cloudrive 通道（`cloudrivechery.mychery.com`）：

- 信封：`{"appId","sign","version":"0100","requestId","data":"<业务JSON字符串>"}`
- 签名：`UPPER(Base64(SHA256("appId=..&data=..&requestId=..&version=0100&secretKey=..")))`
- 请求头：`access_token`（NTSP + JWT）、`userId`（JWT 里的 dtspUserId）、`timestamp`（毫秒）
- 车控：`POST /cheryAppControl/vehicleRemoteControl/vehicleCommand/<指令>` 返回 `seq`，再轮询 `/cheryAppControl/remoteResult/find`

详见仓库根目录的 `cloudrive协议与修复说明.md`。

## 说明

- 接口逆向自奇瑞官方 App，随时可能失效；`resultCode 200` 只表示云端受理，实际执行以 `remoteResult/find` 回执和车况刷新为准。
- 凭据只存本机沙盒，非官方项目，请只在自己有权控制的车辆上使用。
