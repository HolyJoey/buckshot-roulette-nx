Buckshot Roulette NX - crossplay mod for the PC (Steam) version

Lets the PC game play multiplayer with the Switch port (and with other PCs that have this mod), using the same
18-digit lobby codes. Your Steam name, achievements and leaderboards stay as they are.

Install
  1. In Steam: right-click Buckshot Roulette > Manage > Browse local files.
  2. Open the folder with the game's program ("Buckshot Roulette_windows" with Buckshot Roulette.exe, or
     "Buckshot Roulette_linux") and copy override.cfg from this zip into it.
  3. Copy the nx_crossplay folder from this zip into the game's user folder (it already exists if you have played):
       Windows: %APPDATA%\Godot\app_userdata\Buckshot Roulette
       Linux:   ~/.local/share/godot/app_userdata/Buckshot Roulette
     (The game only loads extra scripts from there.)

Play
  - Host: MULTIPLAYER > create a lobby > COPY LOBBY ID, and send that code to the others.
  - Others: copy the code, then JOIN WITH PASTED ID.
  - If someone cannot get in: they find their own code (Switch: + > ONLINE > Show my code; PC: F7, which also copies
    it), the host copies that code and presses F8 (Switch: + > ONLINE > let a player in), and they join again.
  - Same network (LAN): SEARCH FOR LOBBIES lists the lobbies on your network; no code needed.
  - Everyone needs the same game version (the Switch pack is built from a Steam copy of the same version).
  - With the mod, PC players without it (and normal Steam lobbies) cannot join you.
  - A code contains your internet address: share it only with people you play with.

Uninstall
  Delete override.cfg from the game folder (and the nx_crossplay folder from the user folder).
