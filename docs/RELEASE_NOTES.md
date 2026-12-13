# Release notes v1.0.1

A bug-fix update.

## Fixes

- Pressing A during the menu intro no longer closes the game.
- Playing again after beating the dealer no longer shows a white table with no shells.
- The life symbols no longer go missing after you die and continue, in normal mode and in double or nothing.

## Updating

Build a new zip on the [builder website](https://holyjoey.github.io/buckshot-roulette-nx/) and copy it to your SD card
like before (or use the scripts in `BuckshotRouletteNX-1.0.1.zip`). "Preparing shaders" runs once more on the first
start.

If you were testing the fixes with `nx_patch.pck`, **delete** `sdmc:/switch/buckshot_roulette/nx_patch.pck`.

# Release notes v1.0.0

The first release of Buckshot Roulette NX: Buckshot Roulette running natively on the Nintendo Switch (homebrew), on
a custom deko3d renderer. **No game content is included:** you build the game pack from your own Steam copy of the
game (PC version 2.2.x).

## Downloads

- `BuckshotRouletteNX-1.0.0.zip`: for building offline: the Switch program (NRO) and the scripts that build the game
  pack from your Steam copy (`build_pack.bat` for Windows, `build_pack.sh` for Linux, macOS and Steam Deck). Needs
  Python 3. Not needed when you use the website.
- `BuckshotRouletteNX-crossplay-mod-1.0.0.zip`: optional, for PC players who want to play online with Switch players
  (see its `README.txt`).

Install with the [builder website](https://holyjoey.github.io/buckshot-roulette-nx/): pick your game file and it
makes one zip with everything, in your browser (nothing is uploaded); see the [README](../README.md#install). To build
offline instead, use the scripts in the first zip
([Building the pack offline](ADVANCED.md#building-the-pack-offline)).

## What's in it

- **The whole game:** single player, double or nothing, and multiplayer.
- **Full 3D resolution** at about 50-60 fps with the frame-rate lock off, measured at handheld stock clocks; the
  default 30 fps lock keeps it steady. A one-time "Preparing shaders" step on the first start removes shader stutter.
- **Controller and touch:** the game switches between them by itself; the right stick moves a cursor.
- **Port menu (+):** 30 fps lock, 3D scale, dynamic resolution, sharpening, low lighting quality, fps display,
  controller options and the online settings.
- **Online multiplayer without any server:** host in MULTIPLAYER and share the 18-digit lobby code; players on the
  same network find the lobby with SEARCH FOR LOBBIES. Routers are opened automatically (UPnP) where possible, by
  exchanging codes otherwise, or by forwarding a port by hand.
- **Your Switch user's name** in multiplayer: the first time you open MULTIPLAYER it asks which user is playing.
- **Crossplay with PC** through the crossplay mod.
- **Status Monitor** (SaltyNX) can show the frame rate.

## Known issues

### Graphics
- **No real-time shadows.** The Switch uses Godot's simpler OpenGL renderer, which has no shadows in this version.
  Shadow-casting lamps are dimmed slightly to make up for it, so the picture is close to the PC's but not identical.
- **The multiplayer ending's sky** is a bit darker and more teal than on PC, and the cloud pattern differs.
- **The ending shot runs at about 22 fps**, because the sky's lighting is redrawn every frame. Only the ending is
  affected.

### Performance
All frame rates were measured at about **1 GHz CPU and 300 MHz GPU**. Docked or overclocked consoles run faster;
the single-player table should probably reach 60 fps with higher clocks.

- **First start:** "Preparing shaders" takes about 2 minutes, again after every update of the NRO.
- **Loading** takes a few seconds (about 4 s at the table, plus a short pause when you die and get revived).
- **Single player at the table:** 50–57 fps with the 30 fps lock off, with occasional short hitches of 50–80 ms.
  With the lock on (the default) it holds 30.
- **Dynamic resolution** (+ > GRAPHICS) lowers the 3D resolution when frames run slow and raises it again when there
  is room. It helps where the graphics chip is the bottleneck. It is off by default.

### Online
- **Many routers need a code exchange:** if the host's router doesn't open the port by itself (no UPnP), every player
  from outside the host's network needs the code step under **+ > ONLINE**.
- **Some connections can't host or join at all:** strict routers (symmetric NAT) and shared provider addresses
  (CGNAT, common on mobile data) can't connect without forwarding a port by hand, and with CGNAT not even then.
- **On the same network,** players must use SEARCH FOR LOBBIES; codes don't work inside one home network.
- **A lobby code contains the host's IP address.** Only share it with people you trust.
- **PC players** need the crossplay mod and the same game version (2.2.x). Players on the unmodded Steam game can't
  join.
- **No Steam features:** no friend invites, leaderboards or achievements.
- **The join error messages** are English only.
