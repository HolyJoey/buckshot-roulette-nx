# Buckshot Roulette NX

Buckshot Roulette (Godot 4.1) running natively on the Nintendo Switch, on a custom **deko3d** renderer: Godot's
Compatibility renderer drawn straight through the Switch's own GPU API, with shaders compiled on the console.
Measured at about **1 GHz CPU and 300 MHz GPU** (handheld stock clocks, no overclock), it runs at **full 3D
resolution around 50-60 fps** in most of the game with the frame-rate lock off; the default 30 fps lock keeps it
perfectly steady. Docked or overclocked consoles run faster: with higher clocks the single-player table should
probably reach 60 fps.

**No game content is included.** You need your own copy of the game ([Steam](https://store.steampowered.com/app/2835570/Buckshot_Roulette/), PC version 2.2.x).

> Work in progress: there is no release yet.

## Install

**The easy way: the [builder website](https://holyjoey.github.io/buckshot-roulette-nx/).** Pick your game file
(Steam: right-click Buckshot Roulette > Manage > Browse local files) and it makes one zip with everything, in your
browser; nothing is uploaded. Extract the zip to the root of your SD card and continue at step 4.

**Or with the scripts** (offline; needs [Python 3](https://www.python.org/downloads/)):
1. Download `BuckshotRouletteNX-1.0.0.zip` from the [latest release](https://github.com/HolyJoey/buckshot-roulette-nx/releases/latest) and extract it on your PC.
2. Build the game pack from your Steam copy. This also puts the game's own icon on the Switch program.
   - Windows: run `build_pack.bat`. If the game is not in the default Steam folder, drag `Buckshot Roulette.exe` onto it.
   - Linux / macOS / Steam Deck: run `sh build_pack.sh`, or `sh build_pack.sh "/path/to/Buckshot Roulette.exe"`
     (the Linux Steam build works too: `.../Buckshot Roulette_linux/Buckshot Roulette.x86_64`).
3. Copy the `switch` folder to the root of your SD card. This creates `sdmc:/switch/buckshot_roulette/`.

Then:

4. Launch **Buckshot Roulette** from the homebrew menu, opened through a game (hold **R** while starting any game).
   The first start shows "Preparing shaders" for about 2 minutes; later starts skip it. It runs once more
   after you install a new version of the NRO.

After a game update on Steam, build again: everyone you play with needs the same game version.

## Controls

The game switches between controller and touch by itself.
- **Controller**: D-pad or left stick select, **A** confirm, **B** back, **X** reset. The right stick moves a cursor,
  **ZR** clicks.
- **Touch**: tap the screen.
- **+**: the port menu (graphics, controls, online). Settings save when you close it. Sound, language and the
  rest are in the game's own OPTIONS.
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

> **Your code is your IP address.** Anyone who has it can read your public IP address (and from that your rough
> location and internet provider). Only give it to people you trust, and don't post it in public chats or show it on
> a stream. The codes from **Show my code** work the same way.

Your name in the lobby: the first time you open MULTIPLAYER on the Switch, it asks which user is playing and uses
that user's nickname. Change it later under **+ > ONLINE > Choose user**.

**If someone can't join**

Hosting and joining happen in MULTIPLAYER in the main menu. Whether a player from another network gets in with just
the code depends on the host's router: it has to open the port by itself (UPnP). Many routers don't (UPnP is often
off), and then every player joining from outside the host's home network needs one extra step, every time:

1. The player opens **+ > ONLINE > Show my code** and sends that code to the host.
2. The host enters it under **+ > ONLINE > Host: let a player in with their code**.
3. The player joins the host's lobby within a minute (after the host entered the code, not before).

Players on the same network as the host never need this (see LAN below).

The host's router is asked to open the port automatically (UPnP); otherwise both routers are opened by sending to
each other (hole punching). Very strict or shared connections (some mobile and fibre providers) cannot connect.

**If joining still doesn't work: forward a port by hand.** Only the host does this.
1. In your router's settings, forward **UDP port 41950** to the host's Switch or PC. Give that device a fixed
   address in the router (often called DHCP reservation), so the forward keeps pointing at it.
2. Switch: **+ > ONLINE > My router forwards port 41950 to this Switch**. PC with the crossplay mod: press **F9**.
3. Create the lobby again and share the new code. Players join as usual; nothing changes on their side.

This doesn't help when your provider shares one internet address between many customers (CGNAT, common on mobile
and some fibre connections: the internet address your router shows differs from the one websites see), or when
the network blocks the address lookup (the code then only works on your local network).

**Same network (LAN):** SEARCH FOR LOBBIES lists the lobbies on your network; no code needed.

**Crossplay with PC:** PC players with the Steam version can join Switch lobbies (and host them) with the crossplay
mod, `BuckshotRouletteNX-crossplay-mod-*.zip` from the release:
- Install: copy `override.cfg` into the game's folder and the `nx_crossplay` folder into the game's user folder;
  the guide in the zip (README.txt) says where those are on Windows, Linux and Steam Deck. Uninstall: delete both.
- The PC main menu then has **MULTIPLAYER: CROSSPLAY**. Select it to switch to **MULTIPLAYER: STEAM** (the game's
  normal Steam lobbies, with nothing changed) and back; the change applies the next time you start the game.
- On PC, F7 shows and copies your own code, F8 lets in the player whose code is on the clipboard and F9 turns
  "my router forwards port 41950" on and off (the Switch's ONLINE page has the same three).
- Everyone needs the same game version: the Switch pack is built from a Steam copy, so update both together.

## Problems?

Open an issue under [Issues](https://github.com/HolyJoey/buckshot-roulette-nx/issues), or message me on Discord:
`holyjoey.` (the dot at the end is part of the username). Say whether it's the Switch or the PC mod, and what
happened right before.

A log helps: on the Switch `sd:/switch/buckshot_roulette/godot_log.txt`, on PC `logs/godot.log` in the game's user
folder. **Remove your IP address first:** after a multiplayer session the log contains it (the line with
"internet address", and the lobby codes, which are your address too).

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
