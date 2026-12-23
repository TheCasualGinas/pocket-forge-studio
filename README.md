# PocketForge Studio

A mobile-first retro 2D game maker for Android inspired by **GB Studio** and **PICO-8**, built with Flutter. Create games directly on your phone using visual **Scenes, Actors, Triggers, and vertical Event Scripting** — no coding required — and export standalone single-file `.html` web games or `.json` projects.

## Download Android APK

- **[Download PocketForge-Studio-v0.3.1.apk (Android 7.0+)](https://raw.githubusercontent.com/TheCasualGinas/pocket-forge-studio/apk-releases/PocketForge-Studio-v0.3.1.apk)**

## Features

- **Project Hub & Folder-based Projects (`/storage/emulated/0/PocketForge/<Project>/`):**
  - Start with **Empty Project**, **New Project** (Wizard / 4-Genre Demo), or open existing projects with **Open in Folder**.
  - Each project has its own folder (`project.json` + `assets/sprites/`, `tilesets/`, `backgrounds/`, `audio/`, `fonts/`) with automatic external asset syncing.
- **GB Studio-Style World Canvas & Per-Scene Genres:**
  - Infinite blank dot-grid World Canvas with draggable Scene cards, automatic `Change Scene` connection arrows, 1-tap per-scene genre switcher, and focused Scene modes (**Map & Layers** | **Objects & Camera** | **Event Scripting**).
- **Full Layer System (Parallax, Multi-Tile, Entities, Foreground, UI/HUD):**
  - Multiple Parallax Background layers (`parallaxX/Y`, `repeatX`), Ground & Decor tile layers, Entities layer, Foreground overlay layer, and customizable screen-space UI/HUD widgets (HP bar, Variable counter, Label, Sprite icon).
- **Global & Local Variables (GB Studio Style):**
  - Global Variables persist across all scenes; Local Variables (`L0`, `L1`, `L2` or custom names) are scoped per Scene/Actor/Trigger and reset automatically on scene leave.
- **Universal Unicode Default Font + Custom TTF/OTF Fonts:**
  - Bundled **GNU Unifont** (65,000+ Unicode BMP characters & special symbols) + **DejaVu Sans / Mono**, plus dynamic import of any `.ttf` / `.otf` from `assets/fonts/` (also embedded in exported `.html`).
- **Safe In-App Auto-Update:**
  - Automatically checks GitHub Releases, downloads APK updates with progress bar, triggers Android installer, and backs up + migrates older project schemas (`project.json.bak`) safely.
- **4 Built-in Scene Types + Extensible Mechanics:**
  - **Top-Down 2D**, **Platformer 2D**, **Adventure / Action**, **Point & Click / Visual Novel**, and **Custom Hybrid**.
- **Custom Scene Sizes & Camera Control:**
  - Resize scenes per tile, configure Camera Mode (`Follow Player`, `Fixed Point`, `Follow Actor`), live **Camera Zoom (0.5x–3.0x)** preview frame, smooth Camera Pan/Zoom events, and Screen Shake.
- **GB Studio-Style Vertical Event Scripting:**
  - 18 vertical Event Cards with nested `If / Else` and 2–4 option `Show Choices` branches, typewriter Dialogue with variable interpolation (`{coins}`), global Variables & Flags, Actor movement/visibility/animation, Projectiles, HP/HUD control, Scene transitions, and Audio.
- **External Pixel-Art Asset Import & Action Animation Mapper:**
  - Import external **PNG SpriteSheets**, **PNG Tilesets**, **Background PNGs**, and **Audio (`.wav`, `.mp3`, `.ogg`)** from device storage.
  - Slice imported spritesheets by custom frame dimensions and map specific frame sequences (`FPS`, `Loop`, `Flip X`) to actions (`idle_*`, `walk_*`, `jump`, `fall`, `attack`, `hurt`, and custom actions), plus a quick built-in 32-color pixel editor.
- **Responsive Mobile UX & Bilingual UI:**
  - Portrait-first design with automatic Landscape layout adaptation (`NavigationRail` + handheld Playtest controls).
  - 1-tap **Vietnamese / English (`VI` / `EN`)** toggle.
- **Export & Share:**
  - Export self-contained single-file `.html` playable web games (with pixel Canvas runtime, Web Audio retro synth, touch gamepad & keyboard support) and `.json` project files.
  - Includes a built-in 4-scene playable starter demo showcasing all 4 genres.

## Getting Started

```bash
flutter pub get
flutter test
flutter build apk --release
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`.
