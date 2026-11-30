Buckshot Roulette NX - crossplay mod for the PC (Steam) version

Lets the PC game play multiplayer with the Switch port (and with other PCs that have this mod), using the same
18-digit lobby codes. Your Steam name, achievements and leaderboards stay as they are.

Install (two copies)
  1. Copy override.cfg from "game folder" into the game's folder, next to the game's program.
     Steam: right-click Buckshot Roulette > Manage > Browse local files, then open the folder with the program:
       Windows:              Buckshot Roulette_windows  (has Buckshot Roulette.exe)
       Linux / Steam Deck:   Buckshot Roulette_linux    (has Buckshot Roulette.x86_64)
     If an override.cfg is already there (unusual), keep a copy of it: the mod's one replaces it.
  2. Copy the nx_crossplay folder from "user folder" into the game's user folder:
       Windows:              %APPDATA%\Godot\app_userdata\Buckshot Roulette
                             (paste that into the address bar of a File Explorer window)
       Linux / Steam Deck:   ~/.local/share/godot/app_userdata/Buckshot Roulette
                             (Steam Deck: Desktop Mode, Dolphin, show hidden files with Ctrl+H)
       Windows version in Proton:
                             <Steam library>/steamapps/compatdata/2835570/pfx/drive_c/users/steamuser/AppData/
                             Roaming/Godot/app_userdata/Buckshot Roulette
     The user folder exists once the game has been started at least once.
  After a game update, check that override.cfg is still in the game folder (an update can remove it).
  For a newer version of this mod, copy both again over the old files.

Steam or crossplay
  The main menu gets an extra line: MULTIPLAYER: CROSSPLAY. Select it to switch to MULTIPLAYER: STEAM and back.
  The change applies the next time you start the game.
    CROSSPLAY  lobbies use codes: play with Switches and modded PCs, not with unmodded Steam players.
    STEAM      the game's normal Steam lobbies, exactly as without the mod (nothing is changed).

Play (crossplay)
  - Host: MULTIPLAYER > create a lobby > COPY LOBBY ID, and send that code to the others.
  - Others: copy the code, then JOIN WITH PASTED ID.
  - Same network (LAN): SEARCH FOR LOBBIES lists the lobbies on your network; no code needed.
  - If someone cannot get in: they find their own code (Switch: + > ONLINE > Show my code; PC: F7, which also copies
    it), the host copies that code and presses F8 (Switch: + > ONLINE > let a player in), and they join again.
  - Port forwarded by hand (host only: UDP 41950 to this PC)? Press F9 so your codes always use port 41950, then
    create the lobby again. F9 again turns it off.
  - Everyone needs the same game version (the Switch pack is built from a Steam copy of the same version).
  - A code contains your internet address: share it only with people you play with.

Uninstall
  Delete override.cfg from the game folder and the nx_crossplay folder from the user folder.
  (Or switch to MULTIPLAYER: STEAM in the menu: the mod then changes nothing.)

License
  GPL-3.0-or-later (GPL-3.0.md). Source: the Buckshot Roulette NX repository. Buckshot Roulette is (c) Mike Klubnika;
  this mod is not affiliated with the game's developer and contains no game files.
