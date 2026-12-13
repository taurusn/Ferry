#!/bin/sh
# Deploys the Ferry relay to SEET (CONN-31): copies the script and (re)starts the `ferry-relay` container on port 47900.
# The allowlist lives only on SEET in ~/ferry-relay/data/allow.txt (one dial ID per line); this script never touches it.
# Rollback: ssh seet docker rm -f ferry-relay
set -eu
here=$(dirname "$0")
ssh seet 'mkdir -p ~/ferry-relay/data && touch ~/ferry-relay/data/allow.txt'
scp "$here/ferry_relay.py" seet:ferry-relay/ferry_relay.py
ssh seet 'docker rm -f ferry-relay >/dev/null 2>&1 || true
docker run -d --name ferry-relay --restart unless-stopped \
  -p 47900:47900 --memory 128m --log-opt max-size=5m --log-opt max-file=2 \
  -v "$HOME/ferry-relay/ferry_relay.py:/app/ferry_relay.py:ro" \
  -v "$HOME/ferry-relay/data:/data:ro" \
  python:3.13-slim python3 -u /app/ferry_relay.py
sleep 1; docker logs --tail 5 ferry-relay'
