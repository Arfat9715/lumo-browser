# Lumo design extension

Core design layer from the 257-screen Stitch design
(`stitch_lumo_ai_desktop_browser.zip`, 2026-12-31): new tab (07/60),
AI agent side panel (252-257), settings (72 + category screens),
right-click menus (120-125). Solid colours, no gradients, orange
#F26522, fully rounded shapes.

Honest state: this is bundled in the final build artifact and can be
loaded unpacked. It is NOT yet registered as a component extension, so
it does not auto-install on first run. Native window design
(magnification tabs without close cross, screens 102/144; three-dot
menu 118/126; basic video player 180-185; Whisper voice 204-209)
needs Chromium Views/WebUI patches — see
`../0003-native-design.patch.draft`. Those are not in the binary yet.
