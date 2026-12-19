#!/bin/sh
# Render gives us $PORT. The relay listens one port up, the HTTP front owns $PORT.
PORT=${PORT:-27015}
/opt/godot --headless --path /app -- --relay --ws --port=$((PORT + 1)) &
exec node /app/front.js
