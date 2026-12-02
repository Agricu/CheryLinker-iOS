# CheryLinker iOS

奇瑞车控的非官方 iOS 客户端。Android 版 [chery-linker](https://github.com/zyl2135938034-ops/chery-linker) 用 SwiftUI 全原生重写，无第三方依赖。

- 手机号 + 短信验证码登录，自动绑定车辆
- 实时车况：续航、油量/电量、胎压胎温、车锁、车门、车窗、天窗、里程、位置
- 远程车控：解锁/闭锁、后备箱开关、空调、鸣笛寻车、车窗开关，指令经 `remoteResult/find` 轮询回执
- 深色液态玻璃风格界面，主卡为透明底车辆插画

## 目录

```
.
├── CheryLinker-iOS/                  Xcode 工程与全部源码
│   ├── CheryLinker.xcodeproj
│   ├── CheryLinker/                  App / Net / Models / Views ...
│   └── README.md                     源码结构、构建与签名说明
├── cloudrive协议与修复说明.md         接口逆向记录（签名算法、信封、车控、权限树）
├── iOS移植说明.md                     从 Android 移植到 iOS 的改造说明
└── preview/                          模拟器界面截图
```

## 构建

```bash
cd CheryLinker-iOS
xcodebuild -project CheryLinker.xcodeproj -scheme CheryLinker \
  -configuration Release -sdk iphoneos \
  -derivedDataPath /tmp/clbuild \
  CODE_SIGNING_ALLOWED=NO build

mkdir -p Payload && cp -R /tmp/clbuild/Build/Products/Release-iphoneos/CheryLinker.app Payload/
zip -qry CheryLinker-unsigned.ipa Payload
```

真机安装请自行签名（免费 Apple ID 7 天有效），TrollStore 环境可直接安装未签名包。

## 声明

接口来自对官方 App 的抓包分析，非官方项目，随时可能失效。仅限在自己有权控制的车辆上使用。
