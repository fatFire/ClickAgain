<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="ClickAgain アプリアイコン" />
  <h1>ClickAgain</h1>
  <p><strong>アクティブなアプリの Dock アイコンをもう一度クリックして最小化・非表示に。さらに中クリックで新規ウィンドウを開く、macOS 向けネイティブメニューバーツール。</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="最新リリース" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="MIT License" />
    </a>
  </p>

  <p>
    <a href="README.md">English</a> ·
    <a href="README.zh-CN.md">简体中文</a> ·
    <strong>日本語</strong> ·
    <a href="README.ko.md">한국어</a> ·
    <a href="README.ru.md">Русский</a> ·
    <a href="README.es.md">Español</a> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">DMG をダウンロード</a> ·
    <a href="https://clickagain.qingtengstudio.com/">公式サイト</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">不具合を報告</a>
  </p>
</div>

---

## ClickAgain を作った理由

Windows ではタスクバー上のアクティブなアプリをもう一度クリックするだけで最小化でき、中クリックで新しいウィンドウを開けます。一方 macOS では最前面アプリの Dock アイコンをクリックしても何も起こらず、毎回小さな黄色ボタンや `⌘M` / `⌘H` を探す必要があります。

**ClickAgain** は **[QingTengStudio](https://qingtengstudio.com/)** が開発した軽量なネイティブ Swift 6 メニューバーアプリで、この快適な操作感を macOS に自然にもたらします。

| 操作 | macOS 標準の挙動 | ClickAgain 有効時 |
| :--- | :--- | :--- |
| バックグラウンドアプリの Dock アイコンをクリック | 最前面に切り替え | 最前面に切り替え *（変更なし）* |
| **すでに最前面のアプリ**の Dock アイコンをクリック | 何も起きない | **ウィンドウを最小化またはアプリを非表示** |
| **表示ウィンドウが 0 個**のアプリをクリック | 1 つのウィンドウのみ復帰 | **ClickAgain で最小化した全ウィンドウを一括復帰** |
| Dock アプリアイコンを**中クリック** *（任意設定）* | 何も起きない | **新規ウィンドウを開く（未起動なら起動）** |
| ドラッグ・長押し・`⌘`/`⌥`/`⌃`/`⇧` + クリック | 標準の Dock ジェスチャ | 標準の Dock ジェスチャ *（変更なし）* |

---

## 主な機能

- **2 つの収納モード**
  - **ウィンドウを最小化**：現在の操作スペース上の標準ウィンドウを macOS 標準アニメーションで**同時に**最小化。ネイティブフルスクリーンは自動でスキップし、次回クリック時に最小化した全ウィンドウを**一括復元**します。
  - **アプリを非表示**：`⌘H` と同等にアプリ全体を即座に非表示にし、Dock 右側に余計なサムネイルを増やしません。
- **Dock 中クリックで新規ウィンドウを開く** *（設定画面でオン／デフォルトオフ）*
  - Finder・Safari・Chrome・Edge・VS Code などの Dock アイコンを中クリックすると新しいウィンドウを即座に開きます（未起動アプリはそのまま起動）。
  - 既存のアクセシビリティ権限（`AXMenuBar`）で「新規ウィンドウ」メニューをスマート検出し、シークレットウィンドウや新規タブを回避。追加のオートメーション権限ダイアログは一切表示されません。
- **多彩な Status Trio メニューバーアイコン**
  - 標準アイコンに加え、バッテリー残量・Wi-Fi・音量・入力ソースをリアルタイム表示する **iPhone Duo / Status Trio 統合アイコン**へ切替可能。**5 種類の厳選プリセット**と**4 項目のカスタム調整**（円形／角丸四角／直角四角、Wi-Fi／バッテリー％／入力ソース、4 ドット／連続アーク音量、上部表示）に対応。クリック時は従来どおり ClickAgain パネルが開きます。
- **ワンキー一括最小化**
  - デフォルト `⌃⌥Esc`（`⌘⌥⌃M` / `⌘⌥⌃Esc` へ変更可・デフォルトオフ）で現在のスペース上の全標準ウィンドウを**同時最小化**。Carbon グローバルホットキーにより追加権限不要。
- **洗練されたメニューバー UI とワンクリック更新**
  - よく使う操作だけに絞ったミニマルなポップオーバーと、GitHub Releases からのリアルタイム更新確認・ワンクリック自動アップデートを搭載。
- **完全ローカル・単一権限**
  - 必要な権限は「アクセシビリティ」のみ。アナリティクスや余計な通信は一切ありません。

---

## インストール

### Homebrew（推奨）

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### 直接ダウンロード（Developer ID 署名・Apple 公証済み）

1. [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest) から最新の Universal 版 `ClickAgain-x.x.x.dmg`（Apple Silicon / Intel 両対応）をダウンロードします。
2. DMG を開き、**ClickAgain** を **Applications** フォルダへドラッグします。
3. **ClickAgain** を起動し、**システム設定 → プライバシーとセキュリティ → アクセシビリティ** で許可をオンにします（再起動不要で即有効）。

---

## 動作環境

- macOS 14.0 (Sonoma) 以降（Universal：Apple Silicon & Intel）
- アクセシビリティ権限（`AXIsProcessTrusted`）

---

## ソースからビルド

```zsh
brew install xcodegen
./scripts/build.sh
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test
./scripts/package_dmg.sh
```

---

## 謝辞・インスピレーション

- **オープンソース謝辞**：メニューバーの iPhone Duo 統合アイコンおよび多スタイル幾何デザインは、Apache License 2.0 で公開されている **[Status Trio](https://github.com/lingyired/status-trio)**（`lingyired/status-trio`）を参考に改変しています。
- **インスピレーション**：プロダクトおよびデザインの着想提供 **[Panstanic](https://www.panstanic.com)**。

---

## 作者・ライセンス

**[QingTengStudio](https://qingtengstudio.com/)** 制作。  
[MIT License](LICENSE) の下で公開されています。
