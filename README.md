<div align="center">

<img src="assets/banner.png" alt="Lumo Browser by Arafat Labs" width="100%">

# Lumo Browser

**The AI-agent browser — private, light, and yours.**

[![Licence: AGPL-3.0](https://img.shields.io/badge/licence-AGPL--3.0-orange.svg)](LICENSE)
[![Platform: Windows](https://img.shields.io/badge/platform-Windows-blue.svg)](#download)
[![Status: Early development](https://img.shields.io/badge/status-early%20development-yellow.svg)](#status)
[![Based on Chromium](https://img.shields.io/badge/based%20on-Chromium-green.svg)](NOTICE.md)

[Download](#download) · [Features](#features) · [Why Lumo](#why-lumo) · [Build](#build-from-source) · [Licence](#licence)

<img src="assets/demo.gif" alt="Lumo Browser design preview" width="100%">

<sub>Design preview — real screenshots will replace this when the first build ships.</sub>

</div>

---

## Why Lumo

Most browsers were built for clicking. **Lumo is built for AI agents and
the people who work with them** — an agent sidebar beside your tabs, every
AI model in one picker, and privacy defaults that respect you. No account
required, no tracking, no ads.

Lumo is free and open source, created by **Mohammad Arafat (Arafat Labs)**
in Bangladesh, with help from Muse. Developers and free testers from
anywhere are welcome to collaborate — like Linux, this grows together.

## Features

| | |
|---|---|
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/robot-fill.svg" width="20" height="20" alt="AI agent"> **AI agent sidebar** | An agent that can see and work with the page beside it |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/brain-fill.svg" width="20" height="20" alt="AI models"> **Every AI model** | One picker for all current and future models — bring your own key or run a local model; nothing is preselected |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/shield-check-fill.svg" width="20" height="20" alt="Shield"> **Ad & tracker blocking** | Brave-style blocking system (adblock-rust), on by default |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/magnifying-glass-fill.svg" width="20" height="20" alt="Search"> **Lumo Search** | Private search by default, plus Google, Bing, DuckDuckGo, Brave Search, Yahoo, Yandex, Ecosia, Startpage and Mojeek to choose from |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/puzzle-piece-fill.svg" width="20" height="20" alt="Extensions"> **Extensions** | Chrome and Microsoft Edge extensions, plus Developer mode to load your own |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/download-simple-fill.svg" width="20" height="20" alt="Download"> **Fast downloads** | Parallel download in parts, like a download manager, built in |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/magnet-fill.svg" width="20" height="20" alt="Torrent"> **Torrent** | Magnet links and `.torrent` files inside the browser |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/eye-slash-fill.svg" width="20" height="20" alt="Dark Web Access"> **Dark Web Access** | A separate Tor window; `.onion` links open only through Tor, never normal DNS |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/globe-fill.svg" width="20" height="20" alt="VPN"> **VPN config import** | Bring your own WireGuard/OpenVPN configuration |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/key-fill.svg" width="20" height="20" alt="Passwords"> **Passwords** | Saved locally on your PC with Windows encryption — never uploaded |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/moon-fill.svg" width="20" height="20" alt="Low RAM"> **Low RAM** | Sleeping tabs keep many tabs open without eating your device |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/arrows-clockwise-fill.svg" width="20" height="20" alt="Auto-update"> **Auto-update** | New versions ask first, then install from inside the browser |
| <img src="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@2.1.1/assets/fill/translate-fill.svg" width="20" height="20" alt="Languages"> **Multiple languages** | Made in Bangladesh, for the world |

### Honest limits

- **Google Sync does not work** in any third-party browser (Google closed
  it in 2021). Gmail, YouTube and Google sign-in inside tabs work normally,
  like in Brave. Import bookmarks/passwords from Chrome, Edge or Firefox,
  and back up with a passphrase file — see
  [docs/GOOGLE-SYNC-PLAN.md](docs/GOOGLE-SYNC-PLAN.md).
- There is **no free VPN server** — you import your own configuration.
- Lumo Search is private metasearch; results come from upstream engines,
  it does not run its own index yet.

## Download

> **No release yet.** The first Windows build is being produced by the
> staged build workflow. When it is ready, a small installer (about
> 3–4 MB) will download the browser for you, and it will appear here and
> in [Releases](https://github.com/Arfat9715/lumo-browser/releases).

Windows first; macOS and Linux are planned after.

## Status

Early development. The agent layer, design, patch set and installer are
built; the full Chromium Windows build runs in stages on GitHub Actions
(manual dispatch, free public runners). Nothing here is a finished
browser yet — please don't download random "Lumo" installers from
elsewhere.

## Build from source

- `patches/` — Lumo patch set and configuration on top of the pinned
  ungoogled-chromium-windows tree (branding, default search, privacy,
  extensions, Dark Web Access, shield, update).
- `scripts/ci-stage.ps1` — one stage of the staged Windows build.
- `.github/workflows/build-windows-staged.yml` — the staged build
  (native Windows runner, compiler cache, final package as a Release
  asset). See [docs/BUILD-WORKFLOW-NOTES.md](docs/BUILD-WORKFLOW-NOTES.md).
- `lumo-stub.nsi` — small online (stub) installer script; see
  [docs/INSTALLER.md](docs/INSTALLER.md).

Core is Chromium (C++), ad blocking uses Rust (adblock-rust), and the
agent layer is TypeScript — each language where it works best.

## Licence

Lumo's own code is free software under the **GNU Affero General Public
License v3.0** — see [LICENSE](LICENSE). Upstream components keep their
own licences (Chromium is BSD, adblock-rust is MPL-2.0, and more) — see
[NOTICE.md](NOTICE.md). If you distribute a modified Lumo, you must share
its full source under the same licence.

## Credit & support

Created by **Mohammad Arafat — Arafat Labs**, with help from Muse.
Other Arafat Labs projects: [EVP Media](https://github.com/Arfat9715/evp-media),
[PipBar](https://github.com/Arfat9715/pip-bar),
[PIP MENU](https://github.com/Arfat9715/pip-menu).

If Lumo helps you, you can support development:
[Patreon](https://www.patreon.com/c/MohammadArafat) ·
[NOWPayments](https://nowpayments.io/donation/evpmedia)

<div align="center"><sub>Lumo Browser · Arafat Labs · Free for everyone</sub></div>
