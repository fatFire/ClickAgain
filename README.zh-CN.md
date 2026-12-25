<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="ClickAgain 应用图标" />
  <h1>ClickAgain</h1>
  <p><strong>再次点击程序坞（Dock）图标自动最小化或隐藏当前应用，并支持鼠标中键新开窗口，为 macOS 带来如 Windows 任务栏般自然顺手的窗口体验。</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=最新版本" alt="最新版本" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="MIT 开源协议" />
    </a>
  </p>

  <p>
    <a href="README.md">English</a> ·
    <strong>简体中文</strong> ·
    <a href="README.ja.md">日本語</a> ·
    <a href="README.ko.md">한국어</a> ·
    <a href="README.ru.md">Русский</a> ·
    <a href="README.es.md">Español</a> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">下载最新 DMG</a> ·
    <a href="https://clickagain.qingtengstudio.com/">官网演示</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">问题反馈</a>
  </p>
</div>

---

## 为什么做 ClickAgain？

在 Windows 上，打开微信、邮件或浏览器后，再点一下任务栏图标就能顺手收起窗口，鼠标中键还能快速新开一个窗口；但在 macOS 上，再次点击前台应用的 Dock 图标毫无反应，每次都得去左上角找黄色圆点或按 `⌘M` / `⌘H`。

**ClickAgain** 由 **[QingTengStudio](https://qingtengstudio.com/)** 开发出品，是一款纯原生 Swift 6 编写的轻量级菜单栏小工具，帮你自然补齐这块肌肉记忆。

| 操作场景 | macOS 原生行为 | 开启 ClickAgain 后 |
| :--- | :--- | :--- |
| 点击后台应用的 Dock 图标 | 切换该应用到前台 | 切换该应用到前台 *（保持不变）* |
| 再次点击**当前前台应用**的 Dock 图标 | 无反应 | **自动最小化窗口或隐藏应用** |
| 前台应用**没有可见窗口**时点击图标 | 重新打开或恢复单个窗口 | **一键还原全部由 ClickAgain 最小化的窗口** |
| **鼠标中键**点击 Dock 应用图标 *（可选开启）* | 无反应 | **自动新开一个窗口（未运行时直接启动）** |
| 拖拽排序、长按菜单或 `⌘`/`⌥`/`⌃`/`⇧` 组合点击 | 原生 Dock 手势 | 原生 Dock 手势 *（保持不变）* |

---

## 核心特性

- **双模式自由切换**
  - **最小化窗口**：使用系统原生缩放动画**同时**收起当前桌面空间的可见标准窗口（多窗口同刻收起、不逐个错峰），自动跳过原生全屏窗口，对不支持最小化的特殊窗口可自动回退为隐藏；收起后的窗口可在下次点击 Dock 图标时**一次性同刻全部还原**。
  - **隐藏应用**：直接将整个应用隐藏到后台（等效 `⌘H`），不在 Dock 右侧产生额外窗口缩略图，桌面更清爽。
- **鼠标中键点击 Dock 新开窗口** *（设置中默认关闭，按需开启）*
  - 鼠标中键点击访达、Safari、Chrome、Edge、VS Code 等应用的 Dock 图标即可快速新建窗口，未运行的应用将直接启动。
  - 复用现有辅助功能权限检索应用原生菜单栏“新建窗口”（自动排除无痕窗口、新建标签页与新建文件夹，并智能命中 VS Code `⌘⇧N`），搭配定向 `⌘N` 兜底，**不弹任何自动化权限窗口**。
- **多样式 Status Trio 状态栏图标切换**
  - 支持在默认经典图标与 **iPhone Duo / Status Trio 实时融合状态图标**间一键切换：内置 **5 套精选预设**（经典圆环、圆角方环、直角方环、电量数字环、输入法方环），并支持 **4 个维度自由组合**（外框形状、中央 Wi-Fi/电量/中英输入法、底部四点/弧条音量、顶部闪电/电量标识）。点击图标仍直接打开 ClickAgain 控制面板。
- **一键全部最小化**
  - 默认快捷键 `⌃⌥Esc`（可切换为 `⌘⌥⌃M`、`⌘⌥⌃Esc` 或在设置中录制自定义组合键，默认关闭），按下后**同一瞬间**收起所有应用的全部可见窗口，自动跳过原生全屏窗口与排除名单中的应用。基于 Carbon 全局热键实现，无需额外权限。
- **精简苹果风原生菜单栏与实时一键更新**
  - 精简克制的 SwiftUI + AppKit（`LSUIElement`）状态栏控制面板，低频配置归入四标签原生偏好设置窗口；内置 GitHub Releases 实时检查与一键静默挂载、校验、原子替换更新。
- **纯净隐私、单一权限**
  - 仅需授予单一「辅助功能」权限，无广告、无数据埋点、无多余后台联网。

---

## 安装与使用

### Homebrew 安装（推荐）

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### 直接下载安装包（已通过 Developer ID 签名与 Apple 官方公证）

1. 前往 [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest) 下载最新的通用版 `ClickAgain-x.x.x.dmg`（同时支持 Apple Silicon 与 Intel Mac）。
2. 双击打开安装包，将左侧的 **ClickAgain** 拖入右侧 **Applications** 文件夹。
3. 启动 **ClickAgain**，在 **系统设置 → 隐私与安全性 → 辅助功能** 中勾选允许 `ClickAgain`（授权后自动生效，无需重启）。

> **小技巧**：在 macOS 的「系统设置 → 桌面与程序坞」中开启 **将窗口最小化到应用程序图标**，搭配 ClickAgain 的 **最小化窗口** 模式，即可获得最接近 Windows 任务栏的流畅体验。

---

## 系统要求

- macOS 14.0 (Sonoma) 及以上（Universal 通用二进制：支持 Apple Silicon 与 Intel）
- 辅助功能（Accessibility）权限

---

## 从源码构建

```zsh
# 安装 XcodeGen（如尚未安装）
brew install xcodegen

# 编译 Release 版 ClickAgain.app（加 --install 可直接安装到 /Applications）
./scripts/build.sh

# 运行 Swift Testing 单元测试套件
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test

# 打包带 2x Retina 极简背景的 DMG 安装镜像（输出至 dist/ClickAgain-<version>.dmg）
./scripts/package_dmg.sh
```

---

## 项目结构

```text
ClickAgain/
├── App/          # 应用入口、@Observable 全局状态中枢与 SMAppService 开机自启动
├── Core/         # CGEventTap 引擎、Dock AX 探针、纯函数判定策略、Carbon 全局热键、窗口与中键新开窗口控制器、Status Trio 图标渲染与监听、GitHub 更新器
├── Storage/      # UserDefaults 偏好持久化与排除名单模型
├── UI/           # 精简状态栏面板、四标签设置窗口与可复用组件
└── Resources/    # Info.plist（LSUIElement）、Entitlements 与 AppIcon 图标资源
ClickAgainTests/  # Swift Testing 单元测试套件（点击策略、还原判定、中键新开窗口、Status Trio 图标、快捷键与更新器）
scripts/          # 图标生成、Retina DMG 背景渲染、Release 构建与 create-dmg 打包脚本
```

---

## 开源致谢与灵感提供

- **开源致谢**：状态栏 iPhone Duo 融合图标与多样式几何设计致谢并改编自开源项目 **[Status Trio](https://github.com/lingyired/status-trio)**（`lingyired/status-trio`），遵循 [Apache License 2.0](https://github.com/lingyired/status-trio/blob/main/LICENSE) 开源协议。
- **灵感提供**：产品体验与创意灵感致谢 **[Panstanic](https://www.panstanic.com)**。

---

## 出品与开源协议

由 **[QingTengStudio](https://qingtengstudio.com/)** 开发出品。  
本项目基于 [MIT License](LICENSE) 开源。
