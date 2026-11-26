# Buckshot Roulette NX

Buckshot Roulette (Godot 4.1) running natively on the Nintendo Switch, on a custom **deko3d** renderer: Godot's
Compatibility renderer drawn straight through the Switch's own GPU API, with shaders compiled on the console.
It runs a steady **30 fps at full 3D resolution** without overclocking.

**No game content is included.** You need your own copy of the game ([Steam](https://store.steampowered.com/app/2835570/Buckshot_Roulette/), PC version 2.2.x).

> Work in progress: there is no release yet.

## Install

1. Download `BuckshotRouletteNX-1.0.0.zip` from the [latest release](https://github.com/HolyJoey/buckshot-roulette-nx/releases/latest) and extract it on your PC.
2. Build the game pack from your Steam copy (needs [Python 3](https://www.python.org/downloads/)):
   - Windows: run `build_pack.bat`. If the game is not in the default Steam folder, drag `Buckshot Roulette.exe` onto it.
   - Linux / macOS / Steam Deck: run `sh build_pack.sh`, or `sh build_pack.sh "/path/to/Buckshot Roulette.exe"`
     (the Linux Steam build works too: `.../Buckshot Roulette_linux/Buckshot Roulette.x86_64`).
3. Copy the `switch` folder to the root of your SD card. This creates `sdmc:/switch/buckshot_roulette/`.
4. Launch **Buckshot Roulette** from the homebrew menu, opened through a game (hold **R** while starting any game).
   The first start shows "Preparing shaders" for about a minute; later starts skip it.

## Controls

The game switches between controller and mouse by itself.
- **Controller**: D-pad or left stick select, **A** confirm, **B** back, **X** reset.
- **Mouse**: right stick moves the cursor, **ZR** clicks. Or tap the touch screen.
- **+**: the port menu (graphics, controls, sound, cheats). Settings save when you close it.
- **-**: the game's own pause/exit. (CONTROLS > "Swap + and -" puts them the other way round.)

## Graphics settings

Defaults: **30 fps lock on**, 3D scale 100 %, low lighting quality on. The 30 lock keeps the frame rate steady.
You can turn the 30 lock off for higher frame rates; if you do, turn **dynamic resolution** on as well, so the
3D resolution drops (down to 75 % by default) where the game gets heavy.

Multiplayer needs Steam and is not available.

## Building

See [docs/ADVANCED.md](docs/ADVANCED.md) and [engine/README.md](engine/README.md).

## Credits

- **[Mike Klubnika](https://mikeklubnika.itch.io)**: the game, [Buckshot Roulette](https://store.steampowered.com/app/2835570/Buckshot_Roulette/)
- **[r4lix](https://github.com/r4lix)**: the Switch port this version is based on, [buckshot_roulette-nx](https://github.com/r4lix/buckshot_roulette-nx)
- **[Wivi2013](https://github.com/Wivi2013)**: for showing how deko3d is done in his port [mcla-nx](https://github.com/Wivi2013/mcla-nx)
- **[Godot Engine](https://godotengine.org)**, **[devkitPro / libnx](https://github.com/switchbrew/libnx)**,
  **[deko3d](https://github.com/devkitPro/deko3d)** and **[uam](https://github.com/devkitPro/uam)** (fincs)

Licenses: see [LICENSES](LICENSES/README.txt).

## Takedown notice

This is an unofficial fan-made port. If Mike Klubnika or any rights holder wants this project taken down, open an
issue and it will be taken down within 48 hours.
