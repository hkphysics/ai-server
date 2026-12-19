#!/bin/sh
# ssh-tunnel: one SSH connection carrying multiple local port forwards.
#
# Env:
#   TUNNEL_HOST  SSH destination, e.g. joe@dev1.example.com
#   FORWARDS     comma-separated "localport:targethost:targetport" specs,
#                e.g. 11434:localhost:11500,11600:localhost:11600
#   SSH_DIR      mounted SSH material (default /root/ssh)
#
# autossh (-M 0, no monitor port) restarts ssh when it exits; the SSH
# keepalive options below detect dead connections. ExitOnForwardFailure
# makes ssh exit when a forward fails, so autossh retries instead of
# leaving a half-open tunnel behind.
set -eu

: "${TUNNEL_HOST:?TUNNEL_HOST is required}"
: "${FORWARDS:?FORWARDS is required}"

SSH_DIR="${SSH_DIR:-/root/ssh}"

# The SSH mount is read-only; copy it so ssh can write known_hosts and
# enforce key permissions.
if [ -d "$SSH_DIR" ]; then
    rm -rf /root/.ssh
    mkdir -p /root/.ssh
    cp -R "$SSH_DIR"/. /root/.ssh/
    chmod -R go-rwx /root/.ssh
fi

# Each spec binds on all container interfaces (*:) so published ports and
# sibling containers on the compose network can reach the forwards.
L_ARGS=""
for fwd in $(printf '%s' "$FORWARDS" | tr ',' ' '); do
    [ "$(printf '%s' "$fwd" | awk -F: '{print NF}')" -eq 3 ] || {
        echo "ssh-tunnel: bad FORWARDS entry '$fwd' (want localport:targethost:targetport)" >&2
        exit 1
    }
    L_ARGS="$L_ARGS -L *:$(printf '%s' "$fwd")"
done

# shellcheck disable=SC2086  # L_ARGS must word-split into ssh options
exec autossh -M 0 -N $L_ARGS \
    -o StrictHostKeyChecking=accept-new \
    -o ExitOnForwardFailure=yes \
    -o ServerAliveInterval=15 \
    -o ServerAliveCountMax=10 \
    -o TCPKeepAlive=yes \
    -o ConnectTimeout=10 \
    "$TUNNEL_HOST"