# Arcanum CE — lu4nik's fork for macOS and Windows

A fan project. I play Arcanum on a Mac, mostly with the
[Ukrainian translation](https://github.com/lu4nik/arcanum-ua), and this is the engine build I keep
tweaking until the game is comfortable for me. It does not try to preserve the original experience
exactly: if something plays nicer another way (a gamepad, trackpad scrolling, autosaves), it gets
changed. The changes are made with the help of AI (Claude by Anthropic).

Found a bug or want something changed? Open an issue
([here](https://github.com/lu4nik/arcanum-ce/issues), English is fine): I'm happy to
fix things and try ideas.
Please don't report problems of this fork to the upstream project: it is not affiliated with it.

Built on [Arcanum: Community Edition](https://github.com/alexbatalov/arcanum-ce), the open-source
reimplementation of the engine that makes all of this possible; this is a modified build, free for
non-commercial use under the same [Sustainable Use License](LICENSE.md).

## Installing

You need your own copy of the game (GOG or Steam).

- **Windows:** download `arcanum-setup-windows-*.exe` from [Releases](../../releases/latest) and run it.
- **Mac** (Apple Silicon, macOS 12+): download `arcanum-setup-macos-*.zip`, unpack it and open
  Arcanum Setup. No Windows computer is needed: it also unpacks the game from the GOG installer.

Tick what you want: the engine, the Ukrainian translation, the HD textures (3.9 GB). The installer
downloads the newest versions, checks them, and keeps the files it replaces, so uninstalling puts the game
back as it was. Run it again to update: your settings and saves stay.

The installers are not signed. On Windows: SmartScreen → "More info" → "Run anyway". On a Mac: try to open it
once, then System Settings → Privacy & Security → "Open Anyway". On Windows the installer lets ordinary users write to the
game folder, because the game keeps its saves there; that permission stays after uninstalling.

Installing by hand is described [below](#installing-by-hand-on-windows).

## Screenshots

The original picture, and the same place with the HD textures and the optional 2.5D lighting and weather:

| original | HD textures and lighting |
|---|---|
| ![Room by candlelight, lighting off](docs/screenshots/candles-off.jpg) | ![The same room, lighting on](docs/screenshots/candles-on.jpg) |
| ![Bridge at night, lighting off](docs/screenshots/rain-off.jpg) | ![The same bridge in the rain, lighting and weather on](docs/screenshots/rain-on.jpg) |

Up close, without the [HD textures](https://github.com/lu4nik/arcanum-hd) (smoothed with ScaleFX) and with them:

![The same street without the HD textures and with them](docs/screenshots/hd-textures.jpg)

Running before and now, with smooth animation (at half speed; both have the HD textures):

![Running with stepwise and with smooth animation](docs/screenshots/smooth-animation.webp)

## What is in this fork

- **HD textures** (a separate free download, about 4 GB:
  [lu4nik/arcanum-hd](https://github.com/lu4nik/arcanum-hd)): the ground, walls, roofs, objects and
  characters at three times the original resolution, enlarged by AI from the game's own art. They are
  drawn with the 2.5D lighting on. Options › Video › HD Graphics or **F9**. Only the parts of the
  picture that change are drawn anew, which spares the graphics card.
- **Smooth animation:** characters and projectiles glide between animation steps instead of jerking
  from one to the next, and the map scrolls evenly in every frame. The HD textures add in-between poses for the
  characters. Only the picture changes: the rules and the pace of the game are the same.
- **2.5D lighting and weather** (experimental, off by default): lamps, candles and fires light the
  scene and cast shadows; moving water with reflections and foam; rain, snow and fog that follow the
  region; wind in the trees, smoking chimneys. With the HD textures, walls have relief in the light of lamps. Options › Video › 2.5D Lighting or **Shift+F9**; **Shift+F11** cycles the weather.
- **Saves on several computers:** `SaveSync` keeps them in step through a folder of Google Drive,
  iCloud, Syncthing or the like; the game itself does not go online. The rules are in the README of
  the release archive. Off by default.
- **Engine bug fixes.** 50 places where CE behaved differently from the original `Arcanum.exe`,
  found by checking dialogue, scripts, combat, AI, items, spells and stats against its disassembly
  (inverted dialogue conditions, script actions that also ran the next action, a divide that added,
  crippled legs that healed blindness, NPCs picking the worst weapon, and more), plus fixes for
  bugs of the original game itself (unplayed voice lines, NPCs sleeping forever, a crash after hours
  of play). The details are in the commit messages.
- **Gamepad support** (DualSense, DualShock 4, Xbox, Switch Pro, Steam Input) as a virtual mouse and
  keyboard, so every screen works: left stick or touchpad moves the cursor (it pauses on objects),
  square snaps it to the nearest person, door or container, the d-pad walks between buttons, list rows
  and inventory items in windows and between replies in conversations, circle closes windows, the
  right stick pans the map or scrolls lists. Hold L1, L2, R1 or PS for the on-screen button chart.
- **Unofficial Arcanum Patch 2.0.2 support:** its fixes to the engine and data, and its gameplay
  changes (ageing, 95% cap on monster resistances, 4 AP per move in turn-based combat, editable
  follower sheet) under the in-game "UAP Rules" option.
- **Translated games:** NPC prototypes rebuilt from a translated `rules/npc.txt` keep their gender,
  race, stats and spells; generic NPCs placed from an opposite-sex template get a description of
  their own gender.
- **Automatic resolution** and in-game Options › Video › Scale and HD Graphics; wood instead of black
  around the menu screens.
- **Honest hit chance:** the figure shown when aiming counts the target's Dodge.
- **The map cache rebuilds itself** when a patch such as UAP is installed or updated.
- **Movies play on macOS.** Bink videos (logos, intro, story cutscenes, endings) are decoded with a
  minimal static FFmpeg (only the Bink demuxer and decoders), with sound.
- **Sharp, filtered scaling.** The low-res frame is scaled to the screen without blur; what has no HD
  texture can be smoothed with ScaleFX on the GPU. See `Smooth` below.
- **Comfortable fullscreen.** Exclusive fullscreen: the menu bar no longer slides in at the top edge
  and steals the mouse while edge-scrolling; the cursor stays inside the game.
- **Two-finger trackpad panning** of the map (the wheel still scrolls lists over interface windows).
- **Ctrl+click** moves an item to the other side in loot, barter and steal windows (same as a right
  click, which is awkward on a trackpad).
- **Lighter on the processor:** in our tests characters looking around in a crowd take about a fifth of the
  time they did, with the same decisions.
- **Autosave** every few minutes into two rotating slots, never over the F7 quick save. See `AutoSave`.
  Quick saves and autosaves are labelled with the time; dialogue replies can be picked with 1–5.
- **Cyrillic text input** (cp1251): save names, character name and map notes can be typed in Ukrainian.
- **Premade characters** take their name from the translated level scheme.
- **Debug log** in `~/Library/Logs/arcanum-ce.log`, rewritten on every start.
- **Fixes:** texts with the Cyrillic letter «я» (cp1251 byte 0xFF) no longer cut off; UAP 2.x
  Educator's Guide no longer empties two shop inventories; duplicated "ghost" buttons after moving
  windows; black letterbox bars.

Tested on macOS (Apple Silicon) with the GOG version, Unofficial Arcanum Patch 2.0.2 and the Ukrainian
translation. A Windows build (32-bit, built by GitHub Actions) is attached to releases too; it gets
a shorter check, so feedback is welcome.

## Installing by hand on Windows

Download `arcanum-ce-windows-x86-*.zip` from [Releases](../../releases) and copy `arcanum-ce.exe`
and the `HighRes` folder into the game folder, next to the original `Arcanum.exe`, then start
`arcanum-ce.exe` (it is not signed: SmartScreen → "More info" → "Run anyway").

When updating, `HighRes/config.ini` and `HighRes/gamepad.bmp` are replaced: keep your own `config.ini`,
and copy the button chart of a translation back.

## Installing by hand on a Mac

1. You need your own copy of the game (GOG or Steam). Extract the Windows game files, for example
   from the GOG installer with [innoextract](https://constexpr.org/innoextract/)
   (`innoextract setup_arcanum.exe`; if `-I app` gives nothing, extract everything) and put the
   game folder at, say, `/Applications/Arcanum`.
2. Download `arcanum-ce-macos-*.zip` from [Releases](../../releases) and copy its contents into the
   game folder: `Arcanum Community Edition.app`, `HighRes/config.ini`, `HighRes/shaders/`.
3. The app is not notarized by Apple: try to open it once, then System Settings → Privacy & Security →
   **Open Anyway** (on macOS 14 and older: right-click → **Open**), or run
   `xattr -dr com.apple.quarantine "/Applications/Arcanum/Arcanum Community Edition.app"`.
4. Optional: the Unofficial Arcanum Patch data files and a translation are installed into the same
   folder as on Windows.

## Settings (`HighRes/config.ini`)

| key | meaning |
|---|---|
| `Width`, `Height` | internal resolution, scaled to fill the screen; `0` = automatic (e.g. `1152`×`720` is exactly 3× on a 16" MacBook Pro) |
| `Smooth` | HD graphics, ScaleFX and the HD textures if installed: `-1` automatic (on on macOS and with the HD textures), `0` off, `3` on. **F9** switches in game |
| `SmoothUI` | `1` also smooth interface and text, `0` keep them as crisp pixels |
| `AutoSave` | autosave every N real minutes into two rotating slots, `0` off (default `10`) |
| `SaveSync` | full path of the shared saves folder, `0` off |
| `Lighting` | `1` 2.5D lighting, `0` off (default) |
| `Weather` | with the lighting on: `0` off, `1` changing (default), `2` rain, `3` fog |
| `Backdrop` | `1` wood around the 800×600 screens (default), `0` black |
| `WheelScroll` | map panning speed for two-finger swipes, `0` off, negative inverts |
| `Renderer` | `0` OpenGL (default), `1` Metal |
| `Gamepad` | `1` play with a gamepad as mouse and keyboard, `0` off |
| `GamepadCursorSpeed`, `GamepadPanSpeed` | cursor and map-pan speed at full stick, pixels per second |
| `ScrollDist` | how far the view may scroll from the character (the original rule, by Perception; applies to arrow keys, screen edges, trackpad and stick), `0` = no limit |

## Building

```console
$ scripts/build_ffmpeg_bink.sh          # minimal FFmpeg for Bink -> out/ffmpeg-bink
$ cmake --preset macos -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0
$ cmake --build --preset macos-release
```

## Third-party components

- [FFmpeg](https://ffmpeg.org) 7.1 (LGPL-2.1), statically linked, configured with only the Bink
  demuxer and decoders; `scripts/build_ffmpeg_bink.sh` rebuilds it so the app can be relinked.
- [ScaleFX](https://github.com/libretro/glsl-shaders/tree/master/scalefx) shaders by Sp00kyFox (MIT),
  in `first_party/tig/shaders/scalefx`.

---

*The original README of Arcanum: Community Edition follows.*

# Arcanum Community Edition

> [!IMPORTANT]
> This is a beta, technology preview, or whatever other label you have in mind for a pre-release software.

## Status

The game is ready, but I haven't tested everything - just the speedrun - and that was about three months ago, so things might have changed since then.

Regarding the source code, about half of the modules (not half of the code) are in good shape. All APIs have meaningful names, along with brief documentation, annotations, and explanations (see `skill.c` and `quest.c` as examples). The other half may have cryptic names, little to no symbols , and no documentation at all (`anim.c` is extremely large and hard to understand).

## Installation

You must own the game to play. Purchase your copy on [GOG](https://www.gog.com/game/arcanum_of_steamworks_and_magick_obscura) or [Steam](https://store.steampowered.com/app/500810).

<details>
    <summary>Minimum installation</summary>

    ```
    .
    ├── arcanum1.dat
    ├── arcanum2.dat
    ├── arcanum3.dat
    ├── arcanum4.dat
    ├── modules
    │   ├── Arcanum
    │   │   ├── movies
    │   │   │   ├── 00069.bik
    │   │   │   ├── 01138.bik
    │   │   │   ├── 02112.bik
    │   │   │   ├── 50000.bik
    │   │   │   ├── 51169.bik
    │   │   │   ├── 91568.bik
    │   │   │   ├── A0021.bik
    │   │   │   ├── G0021.bik
    │   │   │   └── movies.mes
    │   │   └── sound
    │   │       └── music
    │   │           ├── Arcanum.mp3
    │   │           ├── Caladon.mp3
    │   │           ├── Caladon_Catacombs.mp3
    │   │           ├── Cities.mp3
    │   │           ├── Combat 1.mp3
    │   │           ├── Combat 2.mp3
    │   │           ├── Combat 3.mp3
    │   │           ├── Combat 4.mp3
    │   │           ├── Combat 5.mp3
    │   │           ├── Combat 6.mp3
    │   │           ├── CombatMusic.mp3
    │   │           ├── Dungeons.mp3
    │   │           ├── DwarvenMusic.mp3
    │   │           ├── Interlude.mp3
    │   │           ├── Isle_of_Despair.mp3
    │   │           ├── Kerghan.mp3
    │   │           ├── Mines.mp3
    │   │           ├── Qintara.mp3
    │   │           ├── Tarant.mp3
    │   │           ├── Tarant_Sewers.mp3
    │   │           ├── Towns.mp3
    │   │           ├── Tulla.mp3
    │   │           ├── Vendegoth.mp3
    │   │           ├── Villages.mp3
    │   │           ├── Void.mp3
    │   │           └── Wilderness.mp3
    │   ├── Arcanum.PATCH0
    │   ├── Arcanum.dat
    │   └── Vormantown.dat
    └── tig.dat
    ```
</details>

### Windows

Download and copy `arcanum-ce.exe` to your `Arcanum` folder. It serves as a drop-in replacement for `arcanum.exe`.

### Linux

- Use the Windows installation as a base - it contains the data assets needed to play. Copy the `Arcanum` folder somewhere, for example `/home/john/Desktop/Arcanum`.

- Alternatively, you can extract the required files from the GOG installer:

```console
$ sudo apt install innoextract
$ innoextract ~/Downloads/setup_arcanum.exe -I app
$ mv app Arcanum
```

- Download and copy `arcanum-ce` to this folder.

- Run `./arcanum-ce`.

### macOS

> [!NOTE]
> macOS 10.13 (High Sierra) or higher is required. Runs natively on Intel-based Macs and Apple Silicon.

- Use the Windows installation as a base - it contains the data assets needed to play. Copy the `Arcanum` folder somewhere, for example `/Applications/Arcanum`.

- Alternatively, if you have Homebrew installed, you can extract the required files from the GOG installer:

```console
$ brew install innoextract
$ innoextract ~/Downloads/setup_arcanum.exe -I app
$ mv app /Applications/Arcanum
```

- Download and copy `Arcanum Community Edition.app` to this folder.

- Run `Arcanum Community Edition.app`.

### Android & iOS

These ports are not currently intended for players. Touch controls are not yet implemented, and window management is subpar. No further instructions will be provided until these issues are resolved (but you can easily figure it out, it's not rocket science).

## Building from source

Check [`ci-build.yml`](.github/workflows/ci-build.yml) for details on how the project is compiled.

## Configuration

Several configuration options are available as command-line switches (admittedly not very user-friendly):

- `-4637`: Enable cheat level 3

- `-window`: Run in windowed mode (default is fullscreen)

- `-geometry=1280x720`: Set window size (default is 800x600)

When `HighRes/config.ini` from the Unofficial Arcanum Patch is present in the game directory, Community Edition also imports `Width`, `Height`, `Windowed`, `ShowFPS`, `ScrollFPS`, `ScrollDist`, `Logos`, and `Intro` at startup.

## Contributing

Play the game and file bugs if any (there are likely many). Attach a save game for investigation. Suggestions for quality of life improvements are also welcome. The major objective for 25H2 is to clarify remaining functions.

## License

The source code is this repository is available under the [Sustainable Use License](LICENSE.md).
