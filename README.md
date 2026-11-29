# Buckshot Roulette NX

Buckshot Roulette (Godot 4.1) running natively on the Nintendo Switch, on a custom **deko3d** renderer: Godot's
Compatibility renderer drawn straight through the Switch's own GPU API, with shaders compiled on the console.
Without overclocking (handheld, stock clocks) it runs at **full 3D resolution around 50-60 fps** in most of the
game with the frame-rate lock off; the default 30 fps lock keeps it perfectly steady.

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
   The first start shows "Preparing shaders" for a few minutes (about 5); later starts skip it. It runs once more
   after you install a new version of the NRO.

## Controls

The game switches between controller and touch by itself.
- **Controller**: D-pad or left stick select, **A** confirm, **B** back, **X** reset. The right stick moves a cursor,
  **ZR** clicks.
- **Touch**: tap the screen.
- **+**: the port menu (graphics, controls, sound, cheats). Settings save when you close it.
- **-**: the game's own pause/exit. (CONTROLS > "Swap + and -" puts them the other way round.)

## Graphics settings

Defaults: **30 fps lock on**, 3D scale 100 %, low lighting quality on. The 30 lock keeps the frame rate steady.
You can turn the 30 lock off for higher frame rates; if you do, turn **dynamic resolution** on as well, so the
3D resolution drops (down to 75 % by default) where the game gets heavy.

## Multiplayer

Up to 4 players, online through codes (no Steam account, no server) or on the same network.

**Online (codes)**
1. Host: MULTIPLAYER in the main menu, create a lobby, then COPY LOBBY ID shows your 18-digit code.
2. Others: JOIN WITH PASTED ID and type that code.
3. The host starts the match once everyone is in.

If someone cannot get in: they open **+ > ONLINE > Show my code**, the host enters that code under
**+ > ONLINE > Host: let a player in with their code**, and they join again within a minute.

The host's router is asked to open the port automatically (UPnP); otherwise both routers are opened by sending to
each other (hole punching). Very strict or shared connections (some mobile and fibre providers) cannot connect.
Note: a code contains the host's internet address, so only share it with people you play with.

**Same network (LAN):** SEARCH FOR LOBBIES lists the lobbies on your network; no code needed.

**Crossplay with PC:** PC players with the Steam version can join Switch lobbies (and host them) with the crossplay
mod, `BuckshotRouletteNX-crossplay-mod-*.zip` from the release:
- Install: Windows: double-click `Install (Windows).bat`. Linux / Steam Deck: run `install-linux.sh`.
  It finds the game in your Steam libraries by itself. Uninstall the same way with the Uninstall scripts.
- The PC main menu then has **MULTIPLAYER: CROSSPLAY**. Select it to switch to **MULTIPLAYER: STEAM** (the game's
  normal Steam lobbies, with nothing changed) and back; the change applies the next time you start the game.
- On PC, F7 shows and copies your own code and F8 lets in the player whose code is on the clipboard (the Switch's
  ONLINE page does the same).
- Everyone needs the same game version: the Switch pack is built from a Steam copy, so update both together.

## Status Monitor

With SaltyNX installed, Status Monitor shows the game's frame rate. Open the Status Monitor overlay after the game
has started (it looks for the game when the overlay opens).

## Building

See [docs/ADVANCED.md](docs/ADVANCED.md) and [engine/README.md](engine/README.md).

## Credits

- **[Mike Klubnika](https://mikeklubnika.itch.io)**: the game, [Buckshot Roulette](https://store.steampowered.com/app/2835570/Buckshot_Roulette/)
- **[r4lix](https://github.com/r4lix)**: this project started from their Switch port, [buckshot_roulette-nx](https://github.com/r4lix/buckshot_roulette-nx).
  The deko3d renderer, performance work and most of the port scripts are new.
- **[Wivi2013](https://github.com/Wivi2013)**: for showing how deko3d is done in their port [mcla-nx](https://github.com/Wivi2013/mcla-nx)
- **[Godot Engine](https://godotengine.org)**, **[devkitPro / libnx](https://github.com/switchbrew/libnx)**,
  **[deko3d](https://github.com/devkitPro/deko3d)** and **[uam](https://github.com/devkitPro/uam)** (fincs)

Licenses: see [LICENSES](LICENSES/README.txt).
