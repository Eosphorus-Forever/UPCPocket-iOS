# UPCPocket-iOS

面向中国石油大学（华东）的非官方校园工具。项目使用 Kotlin Multiplatform 实现共享业务层，由 SwiftUI 宿主负责界面和系统交互。

共享模块首阶段支持校方 CAS 网页登录、按教学周同步课表、离线读取已同步周，以及唐岛湾和古镇口的空闲教室查询。使用 `UpcPocket.shared` 访问课表和空闲教室仓库。SwiftUI 宿主接入方式见 [iOS 接入契约](docs/ios-integration.md)。

参与开发时请先阅读 [协作指引](AGENTS.md)。

## 目录分工

- 根目录管理 Gradle Wrapper、依赖版本与 CI。
- [`shared/`](shared/) 放置 KMP 共享业务、iOS 导出和公共测试。
- [`iosApp/`](iosApp/) 放置 SwiftUI 源码与 Xcode 宿主工程，由 SwiftUI 协作方接入。`UPCPocketKit` 的 iOS 下限为 15.0，宿主 target 须设为 15.0 或更高。

## Windows 开发

安装 JDK 17 或更新的 JDK，将 `JAVA_HOME` 指向 JDK。Gradle Wrapper 固定为 8.13，Kotlin 为 2.3.10。以下命令编译 common metadata 和 JVM 模块，并在 JVM 上运行 `commonTest` 与 `jvmTest`。

```powershell
.\gradlew.bat :shared:compileCommonMainKotlinMetadata :shared:jvmTest
```

测试使用合成响应和临时磁盘目录。报告位于 `shared/build/reports/tests/jvmTest/index.html`。

`.\gradlew.bat :shared:build` 还会在 Windows 上编译三个 iOS target 的 Kotlin/Native 库。首次运行需要下载 Kotlin/Native 工具链。Apple framework 链接和 iOS 测试运行需要 macOS。

## CI 与 iOS 联调

KMP CI 在 Ubuntu 和 Windows 上编译 common metadata 并运行 JVM 测试，在 GitHub 托管的 `macos-26` 上用 Xcode 26.0.1 构建 `UPCPocketKit.xcframework`。本地 Windows 可以查看运行结果和下载产物。SwiftUI 侧在 macOS/Xcode 中打开宿主工程。 [KMP CI](https://github.com/UPC-Open-Dev/UPCPocket-iOS/actions/workflows/kmp-ci.yml)

登录 GitHub，打开与待联调提交相符的成功运行，在 **Artifacts** 下载 `UPCPocketKit-xcframework`。解开下载的 ZIP 和其中的 `UPCPocketKit.xcframework.tar.gz`，将框架放入 `iosApp/Frameworks/` 后链接到应用 target。 [下载 Artifact](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts) · [项目接入步骤](docs/ios-integration.md#从-github-actions-获取框架)

## macOS 本地构建

在安装 JDK 17 或更新版本及 Xcode 26.0.1 的 macOS 上运行。

```sh
./gradlew :shared:assembleUPCPocketKitReleaseXCFramework
```

产物为 `shared/build/XCFrameworks/release/UPCPocketKit.xcframework`，包含 ARM64 真机、Apple Silicon 和 Intel 模拟器切片。Xcode 接入、课表登录握手和错误语义见 [iOS 接入契约](docs/ios-integration.md)。

## 上游参考

Android 原项目为 [dlam12138/UPCPocket](https://github.com/dlam12138/UPCPocket)。模块、接口和本地存储的移植依据见 [Android 原版调查](docs/android-reference.md)。
