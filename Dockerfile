# City Drive relay server on Render (free web service, WebSocket, no card).
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl unzip ca-certificates libfontconfig1 nodejs \
 && rm -rf /var/lib/apt/lists/*

# Godot 4.7.2 headless-capable Linux build
RUN curl -sSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip \
 && unzip -q /tmp/godot.zip -d /opt \
 && mv /opt/Godot_v4.7.2-stable_linux.x86_64 /opt/godot \
 && chmod +x /opt/godot \
 && rm /tmp/godot.zip

WORKDIR /app
COPY project.godot net_server.tscn front.js start.sh ./
COPY scripts ./scripts

# build the import cache once so the container starts without importing
RUN /opt/godot --headless --path /app --import || true

# Render health-checks over HTTP and sets $PORT. start.sh answers the check on
# $PORT and hands WebSocket upgrades to the relay on the port above it.
CMD ["/bin/sh", "/app/start.sh"]
