# City Drive relay

The server half of City Drive's online mode: a Godot 4.7.2 headless WebSocket
relay. It holds the player list, assigns spawn slots and forwards every player's
state to everyone else. It builds no city and loads no assets.

## What is in here

- `Dockerfile` - Ubuntu 22.04, downloads the Godot 4.7.2 Linux build, imports
  the project, runs `start.sh`.
- `front.js` - a small Node HTTP front on `$PORT`. It answers any GET with 200
  and pipes WebSocket upgrades to the relay on `$PORT + 1`.
- `start.sh` - starts Godot on `$PORT + 1` in the background, then runs the front.
- `project.godot`, `net_server.tscn`, `scripts/net.gd` - the relay itself.

## Deploy

Render, free instance, Frankfurt, Docker. The service listens on the port Render
gives it; clients connect with `wss://<service>.onrender.com`.

## Do not trust the health check

Render decides a service is healthy by calling HTTP GET on it. `front.js` answers
200 for anything, and it comes up before Godot does, so a green service in the
dashboard - and a 200 from `curl https://<service>.onrender.com` - proves only
that the front is running. It does not prove the relay is up.

On a cold free instance Godot can take most of a minute to start after the front
is already answering. During that window the service looks healthy and every
client that dials fails.

The only proof that the relay is up is a real client joining and getting its
welcome. When checking a deployment, connect a client; do not read the dashboard
and do not read a 200.
