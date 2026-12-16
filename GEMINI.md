# ClickAgain - macOS 再次点击 Dock 图标自动最小化/隐藏当前应用的原生菜单栏工具

Swift 6.0 + SwiftUI + AppKit + ApplicationServices (AXUIElement) + CoreGraphics (CGEventTap) + ServiceManagement (SMAppService) + XcodeGen

<directory>
ClickAgain/ - macOS 应用主源码与资源（4 个子模块：App、Core、Storage、UI 与 Resources）
ClickAgainTests/ - 基于 Swift Testing 的单元测试套件
scripts/ - 离线构建、图标生成、Retina DMG 背景渲染与安装包打包脚本
</directory>

<config>
project.yml - XcodeGen 工程描述文件，定义 ClickAgain 应用与 ClickAgainTests 测试目标
README.md - 英文版开源主页说明文档（含 7 语种切换、功能特性、Status Trio 开源致谢与 Panstanic 灵感提供）
README.zh-CN.md - 简体中文版开源说明文档
README.ja.md - 日语版开源说明文档
README.ko.md - 韩语版开源说明文档
README.ru.md - 俄语版开源说明文档
README.es.md - 西班牙语版开源说明文档
README.fr.md - 法语版开源说明文档
LICENSE - MIT 开源协议（QingTengStudio）
NOTICE - 第三方开源版权与归属声明（包含 Status Trio Copyright 2026 lingyired）
THIRD_PARTY_LICENSES/StatusTrio-Apache-2.0.txt - Status Trio 所采用的 Apache License 2.0 完整协议原文
ClickAgain/Resources/Info.plist - 应用元数据，启用 LSUIElement 菜单栏模式并声明辅助功能说明
ClickAgain/Resources/ClickAgain.entitlements - 应用权限配置，关闭 App Sandbox 以支持全局 CGEventTap 与跨进程 AXUIElement
</config>

[PROTOCOL]: Update this header on change, then check GEMINI.md
