<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="Icono de ClickAgain" />
  <h1>ClickAgain</h1>
  <p><strong>Haz clic de nuevo en el icono del Dock de una app activa para minimizarla u ocultarla — y clic central para abrir una ventana nueva, trayendo la fluidez de la barra de tareas de Windows a macOS.</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="Última versión" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="Licencia MIT" />
    </a>
  </p>

  <p>
    <a href="README.md">English</a> ·
    <a href="README.zh-CN.md">简体中文</a> ·
    <a href="README.ja.md">日本語</a> ·
    <a href="README.ko.md">한국어</a> ·
    <a href="README.ru.md">Русский</a> ·
    <strong>Español</strong> ·
    <a href="README.fr.md">Français</a>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">Descargar DMG</a> ·
    <a href="https://clickagain.qingtengstudio.com/">Sitio web</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">Reportar un error</a>
  </p>
</div>

---

## ¿Por qué ClickAgain?

En Windows, volver a hacer clic en una aplicación activa en la barra de tareas la minimiza al instante, y el clic central abre una nueva ventana. En macOS, hacer clic en el icono del Dock de la app en primer plano no hace nada, obligándote a buscar el diminuto botón amarillo o pulsar `⌘M` / `⌘H`.

**ClickAgain** resuelve esto con una ligera app nativa de barra de menús en Swift 6 creada por **[QingTengStudio](https://qingtengstudio.com/)**.

| Acción | macOS por defecto | Con ClickAgain |
| :--- | :--- | :--- |
| Clic en una app en segundo plano en el Dock | Trae la app al frente | Trae la app al frente *(sin cambios)* |
| Clic en la **app ya activa** en el Dock | No hace nada | **Minimiza las ventanas u oculta la app** |
| Clic en una app activa con **0 ventanas visibles** | Restaura una sola ventana | **Restaura todas las ventanas minimizadas a la vez** |
| **Clic central** en un icono del Dock *(opcional)* | No hace nada | **Abre una nueva ventana (o lanza la app)** |
| Arrastrar, mantener pulsado o `⌘`/`⌥`/`⌃`/`⇧` + clic | Gesto nativo del Dock | Gesto nativo del Dock *(sin cambios)* |

---

## Características

- **Dos modos de colapso**
  - **Minimizar ventanas**: minimiza **simultáneamente** todas las ventanas estándar visibles del espacio actual con la animación nativa de macOS, omite ventanas en pantalla completa y las restaura todas juntas en el siguiente clic.
  - **Ocultar aplicación**: oculta al instante toda la app en segundo plano (equivalente a `⌘H`) sin acumular miniaturas extra en el Dock.
- **Clic central en el Dock para nueva ventana** *(activable en Ajustes, desactivado por defecto)*
  - Haz clic central sobre Finder, Safari, Chrome, Edge, VS Code y más para abrir una ventana nueva al instante (o iniciar la app si estaba cerrada).
  - Reutiliza el permiso de Accesibilidad (`AXMenuBar`) evitando ventanas privadas/incógnito y pestañas nuevas, con soporte para `⌘⇧N` en VS Code y **cero avisos extra de Automatización**.
- **Iconos personalizables Status Trio en la barra de menús**
  - Alterna entre el icono clásico de ClickAgain y los iconos dinámicos **iPhone Duo / Status Trio** (batería, Wi-Fi, volumen e idioma de entrada en tiempo real) con **5 preajustes** y **4 dimensiones personalizables**. Al hacer clic sigue abriéndose el panel de ClickAgain.
- **Minimizar todo con un atajo global**
  - Atajo predeterminado `⌃⌥Esc` (configurable a `⌘⌥⌃M` o `⌘⌥⌃Esc`, desactivado por defecto) que minimiza simultáneamente todas las ventanas visibles mediante Carbon sin permisos adicionales.
- **Interfaz minimalista y actualizaciones en un clic**
  - Popover depurado en SwiftUI + AppKit (`LSUIElement`), lista de apps excluidas, inicio automático (`SMAppService`) y actualización directa desde GitHub Releases.
- **Privado y local**
  - Solo requiere el permiso de **Accesibilidad**. Sin analíticas ni telemetría.

---

## Instalación

### Homebrew (recomendado)

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### Descarga directa (firmado con Developer ID y notarizado por Apple)

1. Descarga el último archivo Universal `ClickAgain-x.x.x.dmg` (Apple Silicon + Intel) desde [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest).
2. Abre el DMG y arrastra **ClickAgain** a la carpeta **Aplicaciones**.
3. Abre **ClickAgain** y concede permiso en **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad** (se activa al instante sin reiniciar).

---

## Requisitos

- macOS 14.0 (Sonoma) o posterior (Universal: Apple Silicon e Intel)
- Permiso de Accesibilidad (`AXIsProcessTrusted`)

---

## Compilar desde el código fuente

```zsh
brew install xcodegen
./scripts/build.sh
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test
./scripts/package_dmg.sh
```

---

## Agradecimientos e inspiración

- **Agradecimientos de código abierto**: la geometría y el diseño multiestilo del icono combinado iPhone Duo en la barra de menús están adaptados de **[Status Trio](https://github.com/lingyired/status-trio)** (`lingyired/status-trio`), bajo la licencia [Apache License 2.0](https://github.com/lingyired/status-trio/blob/main/LICENSE).
- **Inspiración**: inspiración de producto y diseño proporcionada por **[Panstanic](https://www.panstanic.com)**.

---

## Autor y licencia

Creado con mimo por **[QingTengStudio](https://qingtengstudio.com/)**.  
Publicado bajo la licencia [MIT License](LICENSE).
