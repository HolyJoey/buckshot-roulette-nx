Buckshot Roulette NX - crossplay mod for the PC (Steam) version

Lets the PC game play multiplayer with the Switch port (and with other PCs that have this mod), using the same
18-digit lobby codes. Your Steam name, achievements and leaderboards stay as they are.

Install
  Windows:                 double-click "Install (Windows).bat".
  Linux / Steam Deck:      run install-linux.sh (Steam Deck: in Desktop Mode, right-click it > Run In Konsole,
                           or open a terminal here and type ./install-linux.sh).
  The installer finds the game in your Steam libraries by itself. If it can't, it asks for the game folder
  (Steam: right-click Buckshot Roulette > Manage > Browse local files).
  Run it again after a game update, or to install a newer version of this mod.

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
  Windows: double-click "Uninstall (Windows).bat".   Linux / Steam Deck: run uninstall-linux.sh.
  If you had your own override.cfg before, it is put back.

By hand (if the installer does not work for you)
  1. Copy mod/override.cfg into the folder with the game's program
     ("Buckshot Roulette_windows" with Buckshot Roulette.exe, or "Buckshot Roulette_linux").
  2. Copy the mod/nx_crossplay folder into the game's user folder:
       Windows:               %APPDATA%\Godot\app_userdata\Buckshot Roulette
       Linux / Steam Deck:    ~/.local/share/godot/app_userdata/Buckshot Roulette
       Windows game in Proton: <Steam library>/steamapps/compatdata/2835570/pfx/drive_c/users/steamuser/AppData/
                               Roaming/Godot/app_userdata/Buckshot Roulette
  To remove it by hand, delete override.cfg from the game folder and the nx_crossplay folder from the user folder.

License
  GPL-3.0-or-later (GPL-3.0.md). Source: the Buckshot Roulette NX repository. Buckshot Roulette is (c) Mike Klubnika;
  this mod is not affiliated with the game's developer and contains no game files.
