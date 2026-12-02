# UPCPocket SwiftUI 原型

App 支持 iPhone 和 iPad，最低版本为 iOS/iPadOS 17.0。紧凑窗口使用底部标签栏，宽窗口使用侧栏。课表在较宽的内容区并排展示七天，在紧凑窗口通过日期条切换当天课程。共享框架保留 iOS 15.0 部署下限。

## Windows 侧载到 iPad

1. 登录 GitHub，在对应提交成功的 Actions 运行中打开 **Artifacts**，下载 `UPCPocket-unsigned`，解压外层 ZIP 得到 `UPCPocket-unsigned.ipa`。安装前需要使用个人 Apple 账号为设备签名。 [KMP CI](https://github.com/UPC-Open-Dev/UPCPocket-iOS/actions/workflows/kmp-ci.yml)
2. 使用 **Sideloadly** 时，按官网说明安装 Windows 依赖，通过 USB 连接并解锁 iPad，在设备上信任电脑。在 Sideloadly 中选中设备，添加 IPA，使用本人 Apple 账号启动签名和安装。 [Sideloadly 官网](https://sideloadly.io/)
3. 使用 **AltStore Classic** 时，先用 Windows 的 AltServer 给 iPad 安装 AltStore Classic，将 IPA 传到 iPad「文件」。保持设备通过 USB 连接电脑或与 AltServer 同处一个局域网，在 **My Apps** 点 **+** 并选择该 IPA。 [AltStore Windows 安装](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) · [AltServer 连接](https://faq.altstore.io/altstore-classic/altserver)

设备提示启用开发者模式时，打开「设置 → 隐私与安全性 → 开发者模式」，按提示重启并确认。若提示开发者未受信任，在「设置 → 通用 → VPN 与设备管理」中信任对应的个人签名。免费账号签名有效期通常为 7 天，可使用所选工具刷新。 [Apple 开发者模式说明](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) · [AltStore 刷新说明](https://faq.altstore.io/altstore-classic/your-altstore)

### 试跑顺序

1. 打开首页和课表，确认首次启动提示暂无缓存。点「登录并同步」，在校方页面用本人校园账号登录并完成学校要求的验证。周课表出现七个日期。完整同步的空周显示「本周无课」。
2. 断网或结束 App 后重新打开。查看此前同步过的周，再切到一个未同步周。回首页确认「今日课程」仍按上海校园日期显示。
3. 在空闲教室选唐岛湾或古镇口，设置日期和节次后查询。查询完成后可用学校返回的教学楼选项缩小范围。步骤中出现请求错误时可重试。
4. 在设置修改常用校区，检查空闲教室切换。退出登录并清缓存后，确认首页和课表回到无缓存状态。

## macOS 构建

在装有 Xcode 26.0.1、相容 iOS Simulator runtime 和 JDK 17 或更新版本的 macOS 上运行。首次使用可通过 `brew install xcodegen` 安装 XcodeGen。 [XcodeGen 安装说明](https://github.com/yonaskolb/XcodeGen#installing)

```sh
./gradlew :shared:assembleUPCPocketKitReleaseXCFramework
mkdir -p iosApp/Frameworks
ditto shared/build/XCFrameworks/release/UPCPocketKit.xcframework iosApp/Frameworks/UPCPocketKit.xcframework
(cd iosApp && xcodegen generate)
open iosApp/UPCPocket.xcodeproj
```

如需使用 CI 构建的框架，下载并解包至同一目录后直接生成工程。更新框架时先将旧框架移出该目录。生成工程以 `project.yml` 为准，修改目标配置后再次生成。 [框架下载说明](../docs/ios-integration.md#从-github-actions-获取框架)

在 Xcode 选择 `UPCPocket` Scheme 和一个 iPad 或 iPhone 模拟器，执行 **Product → Test**。命令行可用 `xcodebuild -project iosApp/UPCPocket.xcodeproj -scheme UPCPocket -showdestinations` 列出设备，再使用相应的模拟器 ID。

```sh
xcodebuild -project iosApp/UPCPocket.xcodeproj -scheme UPCPocket \
  -destination 'platform=iOS Simulator,id=<模拟器 ID>' test
```

Swift 单元测试使用合成数据验证课表与登录状态、时间和布局判定、错误映射及空闲教室筛选。真机登录和签名安装按本页试跑顺序执行。
