# Lumo Browser

**Lumo Browser by Arafat Labs** — an AI-agent browser built on Chromium
(via ungoogled-chromium), with its own design, ad blocking, torrent and
parallel downloads, a Dark Web Access (Tor) window, VPN config import,
Chrome/Edge extension support, and a choice of search engines with
**Lumo Search** as the default.

> Status: early development. The Windows build is produced by a staged
> GitHub Actions workflow (`.github/workflows/build-windows-staged.yml`,
> manual dispatch only). No release is published yet.

## Layout

- `patches/` — Lumo patch set and configuration applied on top of the
  pinned ungoogled-chromium-windows tree.
- `scripts/ci-stage.ps1` — one stage of the staged Windows build.
- `docs/` — build workflow notes, installer notes, Google account plan.
- `lumo-stub.nsi` — small online (stub) installer script.

## Licence

Lumo Browser is free software under the **GNU Affero General Public
License v3.0** — see [LICENSE](LICENSE). Upstream components keep their
own licences — see [NOTICE.md](NOTICE.md).

## Credit

Created by **Mohammad Arafat (Arafat Labs)**, with help from Muse.
Developers and free testers are welcome to collaborate.
