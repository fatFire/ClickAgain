<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="ClickAgain 앱 아이콘" />
  <h1>ClickAgain</h1>
  <p><strong>활성 앱의 Dock 아이콘을 다시 클릭해 최소화하거나 숨기고, 가운데 클릭으로 새 창을 여는 macOS 네이티브 메뉴 막대 유틸리티입니다.</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="최신 릴리스" />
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
    <a href="README.ja.md">日本語</a> ·
    <strong>한국어</strong> ·
    <a href="README.ru.md">Русский</a> ·
    <a href="README.es.md">Español</a> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">DMG 다운로드</a> ·
    <a href="https://clickagain.qingtengstudio.com/">공식 웹사이트</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">이슈 제보</a>
  </p>
</div>

---

## 왜 ClickAgain인가요?

Windows에서는 작업 표시줄에서 이미 활성화된 앱을 한 번 더 클릭하면 최소화되고, 가운데 클릭으로 새 창을 바로 열 수 있습니다. 하지만 macOS에서는 전면 앱의 Dock 아이콘을 다시 클릭해도 아무 반응이 없어 매번 작은 노란색 버튼이나 `⌘M` / `⌘H`를 눌러야 합니다.

**ClickAgain**은 **[QingTengStudio](https://qingtengstudio.com/)**에서 개발한 가벼운 네이티브 Swift 6 메뉴 막대 앱으로, macOS에 자연스러운 창 전환 경험을 더해 줍니다.

| 동작 | 기본 macOS | ClickAgain 사용 시 |
| :--- | :--- | :--- |
| 백그라운드 앱 Dock 아이콘 클릭 | 앱을 전면으로 전환 | 앱을 전면으로 전환 *(동일)* |
| **현재 활성화된 앱**의 Dock 아이콘 클릭 | 반응 없음 | **창 최소화 또는 앱 숨기기** |
| **표시된 창이 없는** 앱 아이콘 클릭 | 창 하나만 복원 | **ClickAgain이 최소화한 모든 창을 한 번에 복원** |
| Dock 앱 아이콘 **가운데 클릭** *(선택 설정)* | 반응 없음 | **새 창 열기 (미실행 시 앱 실행)** |
| 드래그, 길게 누르기, `⌘`/`⌥`/`⌃`/`⇧` + 클릭 | 기본 Dock 제스처 | 기본 Dock 제스처 *(동일)* |

---

## 주요 기능

- **두 가지 접기 모드**
  - **창 최소화**: 현재 스페이스의 모든 표준 창을 macOS 네이티브 애니메이션으로 **동시에** 최소화합니다. 전체 화면 창은 자동으로 건너뛰며, 다음 Dock 클릭 시 최소화했던 모든 창을 **한 번에 복원**합니다.
  - **앱 숨기기**: `⌘H`와 동일하게 앱 전체를 즉시 숨겨 Dock 오른쪽에 불필요한 썸네일이 쌓이지 않습니다.
- **Dock 가운데 클릭으로 새 창 열기** *(설정에서 켜기 / 기본 꺼짐)*
  - Finder, Safari, Chrome, Edge, VS Code 등의 Dock 아이콘을 가운데 클릭하면 즉시 새 창을 열고, 실행 중이 아닌 앱은 바로 실행합니다.
  - 기존 손쉬운 사용 권한(`AXMenuBar`)으로 기본 "새 창" 메뉴를 스마트 매칭(시크릿 창·새 탭 제외, VS Code `⌘⇧N` 지원)하며, 추가 자동화 권한 팝업이 뜨지 않습니다.
- **다양한 Status Trio 메뉴 막대 아이콘**
  - 기본 아이콘 외에 실시간 배터리·Wi-Fi·음량·입력 소스를 통합 표시하는 **iPhone Duo / Status Trio 아이콘**으로 전환할 수 있습니다. **5가지 프리셋**과 **4가지 맞춤 옵션**(원형/둥근 사각형/직각 사각형, Wi-Fi/배터리 %/입력 소스, 4점/아크 음량, 상단 표시)을 제공하며 클릭 시 ClickAgain 패널이 열립니다.
- **단축키로 모든 창 한 번에 최소화**
  - 기본 `⌃⌥Esc`(`⌘⌥⌃M` / `⌘⌥⌃Esc` 변경 가능, 기본 꺼짐)로 현재 스페이스의 모든 표준 창을 **동시에** 최소화합니다. Carbon 전역 단축키 기반으로 추가 권한이 필요 없습니다.
- **간결한 네이티브 UI 및 원클릭 업데이트**
  - 핵심 조작만 남긴 미니멀 메뉴 막대 팝오버, GitHub Releases 실시간 확인 및 원클릭 자동 업데이트, 앱 제외 목록, 로그인 시 자동 실행(`SMAppService`)을 지원합니다.
- **프라이버시 중심·단일 권한**
  - macOS **손쉬운 사용** 권한 하나만 필요하며, 분석·추적이나 불필요한 네트워크 요청이 전혀 없습니다.

---

## 설치 방법

### Homebrew (권장)

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### 직접 다운로드 (Developer ID 서명 및 Apple 공증 완료)

1. [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest)에서 최신 Universal `ClickAgain-x.x.x.dmg`(Apple Silicon & Intel)를 다운로드합니다.
2. DMG를 열고 **ClickAgain**을 **Applications** 폴더로 드래그합니다.
3. **ClickAgain**을 실행한 뒤 **시스템 설정 → 개인정보 보호 및 보안 → 손쉬운 사용**에서 권한을 허용하면 재시작 없이 즉시 동작합니다.

---

## 시스템 요구 사항

- macOS 14.0 (Sonoma) 이상 (Universal: Apple Silicon & Intel)
- 손쉬운 사용 권한 (`AXIsProcessTrusted`)

---

## 소스에서 빌드

```zsh
brew install xcodegen
./scripts/build.sh
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test
./scripts/package_dmg.sh
```

---

## 오픈소스 감사 및 영감

- **오픈소스 감사**: 메뉴 막대 iPhone Duo 통합 아이콘 및 멀티 스타일 지오메트리 디자인은 Apache License 2.0 라이선스의 **[Status Trio](https://github.com/lingyired/status-trio)**(`lingyired/status-trio`)를 참고하여 적용했습니다.
- **영감 제공**: 제품 및 디자인 영감 **[Panstanic](https://www.panstanic.com)**.

---

## 제작 및 라이선스

**[QingTengStudio](https://qingtengstudio.com/)** 제작.  
[MIT License](LICENSE)로 배포됩니다.
