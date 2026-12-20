<div align="center">
  <img src="ClickAgain/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="112" height="112" alt="Icône ClickAgain" />
  <h1>ClickAgain</h1>
  <p><strong>Cliquez à nouveau sur l'icône d'une app active dans le Dock pour la réduire ou la masquer — et clic molette pour ouvrir une nouvelle fenêtre, apportant le confort de la barre des tâches Windows sur macOS.</strong></p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">
      <img src="https://img.shields.io/github/v/release/qingtengCHINA/ClickAgain?style=flat-square&color=2563EB&label=Release" alt="Dernière version" />
    </a>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+" />
    <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.0" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-10B981?style=flat-square" alt="Licence MIT" />
    </a>
  </p>

  <p>
    <a href="README.md">English</a> ·
    <a href="README.zh-CN.md">简体中文</a> ·
    <a href="README.ja.md">日本語</a> ·
    <a href="README.ko.md">한국어</a> ·
    <a href="README.ru.md">Русский</a> ·
    <a href="README.es.md">Español</a> ·
    <strong>Français</strong>
  </p>

  <p>
    <a href="https://github.com/qingtengCHINA/ClickAgain/releases/latest">Télécharger le DMG</a> ·
    <a href="https://clickagain.qingtengstudio.com/">Site web</a> ·
    <a href="https://qingtengstudio.com/">QingTengStudio</a> ·
    <a href="https://github.com/qingtengCHINA/ClickAgain/issues">Signaler un bug</a>
  </p>
</div>

---

## Pourquoi ClickAgain ?

Sous Windows, cliquer à nouveau sur une application active dans la barre des tâches la réduit instantanément, et le clic central ouvre une nouvelle fenêtre. Sous macOS, cliquer sur l'icône du Dock de l'application au premier plan ne fait rien — vous obligeant à viser le minuscule bouton jaune ou à presser `⌘M` / `⌘H`.

**ClickAgain** comble ce manque grâce à un utilitaire natif léger en Swift 6 conçu par **[QingTengStudio](https://qingtengstudio.com/)**.

| Action | macOS par défaut | Avec ClickAgain |
| :--- | :--- | :--- |
| Cliquer sur une app en arrière-plan | Passe l'app au premier plan | Passe l'app au premier plan *(inchangé)* |
| Cliquer sur l'**app déjà active** dans le Dock | Ne fait rien | **Réduit les fenêtres ou masque l'app** |
| Cliquer sur une app active avec **0 fenêtre visible** | Restaure une seule fenêtre | **Restaure toutes les fenêtres réduites en une fois** |
| **Clic central** sur une icône du Dock *(optionnel)* | Ne fait rien | **Ouvre une nouvelle fenêtre (ou lance l'app)** |
| Glisser, appui long ou `⌘`/`⌥`/`⌃`/`⇧` + clic | Geste natif du Dock | Geste natif du Dock *(inchangé)* |

---

## Fonctionnalités

- **Deux modes de repli**
  - **Réduire les fenêtres** : réduit **simultanément** toutes les fenêtres standard visibles sur l'espace actuel avec l'animation native macOS, ignore le plein écran et les restaure toutes ensemble au clic suivant.
  - **Masquer l'application** : masque instantanément l'application (équivalent à `⌘H`) sans ajouter de vignettes à droite du Dock.
- **Clic central sur le Dock pour une nouvelle fenêtre** *(activable dans Réglages, désactivé par défaut)*
  - Un clic central sur Finder, Safari, Chrome, Edge, VS Code, etc. ouvre immédiatement une nouvelle fenêtre (ou lance l'application si elle est fermée).
  - Réutilise la permission d'Accessibilité (`AXMenuBar`), ignore la navigation privée et les nouveaux onglets, prend en charge `⌘⇧N` dans VS Code — **aucune permission d'Automatisation supplémentaire requise**.
- **Icônes personnalisables Status Trio dans la barre des menus**
  - Basculez entre l'icône classique ClickAgain et les icônes temps réel **iPhone Duo / Status Trio** (batterie, Wi-Fi, volume, méthode de saisie) grâce à **5 préréglages** et **4 dimensions configurables**. Un clic ouvre toujours le panneau ClickAgain.
- **Tout réduire d'un seul raccourci**
  - Raccourci par défaut `⌃⌥Esc` (modifiable en `⌘⌥⌃M` ou `⌘⌥⌃Esc`, désactivé par défaut) réduisant simultanément toutes les fenêtres visibles via Carbon sans permission supplémentaire.
- **Interface épurée et mise à jour en un clic**
  - Popover SwiftUI + AppKit (`LSUIElement`) minimaliste, liste d'exclusions, lancement à l'ouverture (`SMAppService`) et mise à jour atomique depuis GitHub Releases.
- **Privé et local**
  - Nécessite uniquement la permission **Accessibilité**. Zéro télémétrie, zéro pistage.

---

## Installation

### Homebrew (recommandé)

```zsh
brew install --cask qingtengCHINA/tap/clickagain
```

### Téléchargement direct (signé Developer ID et notarié par Apple)

1. Téléchargez le dernier fichier Universal `ClickAgain-x.x.x.dmg` (Apple Silicon + Intel) sur [GitHub Releases](https://github.com/qingtengCHINA/ClickAgain/releases/latest).
2. Ouvrez le DMG et glissez **ClickAgain** dans le dossier **Applications**.
3. Lancez **ClickAgain** et accordez l'accès dans **Réglages Système → Confidentialité et sécurité → Accessibilité** (actif immédiatement sans redémarrer).

---

## Configuration requise

- macOS 14.0 (Sonoma) ou ultérieur (Universal : Apple Silicon & Intel)
- Permission d'Accessibilité (`AXIsProcessTrusted`)

---

## Compiler depuis les sources

```zsh
brew install xcodegen
./scripts/build.sh
xcodebuild -project ClickAgain.xcodeproj -scheme ClickAgain -configuration Debug -derivedDataPath build test
./scripts/package_dmg.sh
```

---

## Remerciements et inspiration

- **Remerciements open source** : la géométrie et le design multi-styles de l'icône combinée iPhone Duo dans la barre des menus sont adaptés de **[Status Trio](https://github.com/lingyired/status-trio)** (`lingyired/status-trio`), distribué sous licence [Apache License 2.0](https://github.com/lingyired/status-trio/blob/main/LICENSE).
- **Inspiration** : inspiration produit et design fournie par **[Panstanic](https://www.panstanic.com)**.

---

## Auteur et licence

Conçu avec soin par **[QingTengStudio](https://qingtengstudio.com/)**.  
Distribué sous licence [MIT License](LICENSE).
