# PocketForge Studio

A mobile-first retro 2D game maker for Android inspired by **GB Studio** and **PICO-8**, built with Flutter. Create games directly on your phone using visual **Scenes, Actors, Triggers, and vertical Event Scripting** — no coding required — and export standalone single-file `.html` web games or `.json` projects.

## Download Android APK

- **[Download PocketForge-Studio-v0.1.0.apk (Android 7.0+)](https://github.com/TheCasualGinas/pocket-forge-studio/raw/apk-releases/PocketForge-Studio-v0.1.0.apk)**

## Features

- **4 Built-in Scene Types + Extensible Mechanics:**
  - **Top-Down 2D** (4-direction RPG / Zelda / Pokémon)
  - **Platformer 2D** (gravity, jumping, one-way platforms, ladders, hazards)
  - **Adventure / Action** (top-down with B-button shooting, enemy HP, contact damage, `On Hit` / `On Defeat`)
  - **Point & Click / Visual Novel** (direct touch tap-to-interact)
  - **Custom Hybrid** (adjustable gravity, move speed, jump force, attack & tap-interact toggles)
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
