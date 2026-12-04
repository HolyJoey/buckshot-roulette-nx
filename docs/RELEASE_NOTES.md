# Release notes (draft for v1.0.0)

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
- **Single player at the table:** 50–55 fps with the 30 fps lock off, with occasional short hitches of 50–80 ms.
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
