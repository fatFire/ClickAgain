<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="Иконка ClickAgain" />
  <h1>ClickAgain</h1>
  <p><strong>Повторный клик по иконке активного приложения в Dock сворачивает или скрывает его — а клик средней кнопкой мыши открывает новое окно, перенося привычки панели задач Windows на macOS.</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="Последний релиз" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="Лицензия MIT" />
    </a>
  </p>

  <p>
    <a href="README.md">English</a> ·
    <a href="README.zh-CN.md">简体中文</a> ·
    <a href="README.ja.md">日本語</a> ·
    <a href="README.ko.md">한국어</a> ·
    <strong>Русский</strong> ·
    <a href="README.es.md">Español</a> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">Скачать DMG</a> ·
    <a href="https://clickagain.qingtengstudio.com/">Сайт</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">Сообщить о проблеме</a>
  </p>
</div>

---

## Зачем нужен ClickAgain?

В Windows повторный клик по активному приложению на панели задач мгновенно сворачивает его, а клик колёсиком мыши открывает новое окно. В macOS клик по иконке активного приложения в Dock не делает ничего — приходится искать маленькую жёлтую кнопку или нажимать `⌘M` / `⌘H`.

**ClickAgain** — компактная нативная утилита для строки меню на Swift 6 от **[QingTengStudio](https://qingtengstudio.com/)**, которая естественно решает эту задачу.

| Действие | Стандартная macOS | С ClickAgain |
| :--- | :--- | :--- |
| Клик по фоновому приложению в Dock | Выводит на передний план | Выводит на передний план *(без изменений)* |
| Повторный клик по **активному приложению** в Dock | Ничего не происходит | **Сворачивает окна или скрывает приложение** |
| Клик по активному приложению **без видимых окон** | Восстанавливает одно окно | **Восстанавливает все свёрнутые ClickAgain окна сразу** |
| **Средний клик** по иконке в Dock *(опционально)* | Ничего не происходит | **Открывает новое окно (или запускает приложение)** |
| Перетаскивание, долгое нажатие или `⌘`/`⌥`/`⌃`/`⇧` + клик | Стандартный жест Dock | Стандартный жест Dock *(без изменений)* |

---

## Возможности

- **Два режима сворачивания**
  - **Свернуть окна**: **одновременно** сворачивает все видимые стандартные окна в текущем пространстве Spaces с нативной анимацией macOS, аккуратно пропускает полноэкранные окна и восстанавливает все свёрнутые окна разом при следующем клике.
  - **Скрыть приложение**: мгновенно скрывает приложение в фон (аналог `⌘H`) без лишних миниатюр в правой части Dock.
- **Средний клик по Dock для открытия нового окна** *(включается в настройках, по умолчанию выключено)*
  - Клик средней кнопкой мыши по Finder, Safari, Chrome, Edge, VS Code и другим иконкам в Dock открывает новое окно (или запускает приложение, если оно закрыто).
  - Использует уже выданное разрешение Универсального доступа (`AXMenuBar`), автоматически избегает приватных окон/вкладок и поддерживает `⌘⇧N` в VS Code — **без лишних запросов прав Автоматизации**.
- **Настраиваемая иконка строки меню Status Trio**
  - Переключение между классической иконкой ClickAgain и живыми комбинированными иконками **iPhone Duo / Status Trio** (заряд батареи, Wi-Fi, громкость, раскладка клавиатуры): **5 готовых пресетов** и **4 параметра настройки** (форма кольца, центр, индикатор громкости, верхний маркер). Клик по иконке по-прежнему открывает панель ClickAgain.
- **Свернуть все окна одной горячей клавишей**
  - По умолчанию `⌃⌥Esc` (можно сменить на `⌘⌥⌃M` или `⌘⌥⌃Esc`, выключено по умолчанию) — мгновенно сворачивает все окна на текущем рабочем столе без дополнительных разрешений.
- **Минималистичный нативный интерфейс и автообновление**
  - Лаконичная панель меню на SwiftUI + AppKit (`LSUIElement`), список исключений, автозапуск (`SMAppService`) и обновление в один клик через GitHub Releases.
- **Конфиденциальность и минимум прав**
  - Требуется только доступ к **Универсальному доступу (Accessibility)**. Без аналитики и телеметрии.

---

## Установка

### Homebrew (рекомендуется)

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### Прямая загрузка (подписано Developer ID и нотаризовано Apple)

1. Скачайте актуальный Universal-образ `ClickAgain-x.x.x.dmg` (Apple Silicon + Intel) из [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest).
2. Откройте DMG и перетащите **ClickAgain** в папку **Applications**.
3. Запустите **ClickAgain** и выдайте разрешение в **Системные настройки → Конфиденциальность и безопасность → Универсальный доступ** (заработает сразу без перезапуска).

---

## Системные требования

- macOS 14.0 (Sonoma) и новее (Universal: Apple Silicon и Intel)
- Разрешение Универсального доступа (`AXIsProcessTrusted`)

---

## Сборка из исходников

```zsh
brew install xcodegen
./scripts/build.sh
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test
./scripts/package_dmg.sh
```

---

## Благодарности и вдохновение

- **Открытый исходный код**: геометрия и многостилевой дизайн комбинированной иконки строки меню iPhone Duo адаптированы из проекта **[Status Trio](https://github.com/lingyired/status-trio)** (`lingyired/status-trio`), распространяемого под лицензией [Apache License 2.0](https://github.com/lingyired/status-trio/blob/main/LICENSE).
- **Вдохновение**: продуктовое и дизайнерское вдохновение — **[Panstanic](https://www.panstanic.com)**.

---

## Автор и лицензия

Создано в **[QingTengStudio](https://qingtengstudio.com/)**.  
Распространяется под лицензией [MIT License](LICENSE).
