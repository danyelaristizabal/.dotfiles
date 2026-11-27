#!/usr/bin/env bash
# Attach this terminal to the project's Claude Code agent running inside herdr,
# starting the herdr server and the agent first if they aren't running.
#
# One agent per project (git root, else cwd), named claude-<project>. Because the
# agent lives in the herdr server, it survives closing nvim and also shows up in
# the herdr TUI. Detach with ctrl+b q.
set -euo pipefail

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
# herdr agent names must match [a-z][a-z0-9_-]{0,31}
slug=$(basename "$root" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9_-' '-' | sed 's/^-*//; s/-*$//')
name="claude-${slug}"
name=${name:0:32}

# captured first: piping into grep -q makes herdr exit on SIGPIPE, which pipefail reports as failure
server_running() { grep -q '^status: running' <<<"$(herdr status server 2>/dev/null)"; }

if ! server_running; then
	nohup herdr server >/dev/null 2>&1 &
	for _ in $(seq 50); do
		server_running && break
		sleep 0.1
	done
	server_running || { echo "herdr server failed to start" >&2; exit 1; }
fi

if ! herdr agent get "$name" >/dev/null 2>&1; then
	pane=$(herdr workspace create --cwd "$root" --label "$name" --no-focus | jq -er '.result.root_pane.pane_id')
	# agent start fails with agent_not_ready when Claude opens on a prompt (e.g. folder
	# trust); the agent still exists then, so attach and let the user answer it.
	herdr agent start "$name" --kind claude --pane "$pane" >/dev/null ||
		herdr agent get "$name" >/dev/null
fi

exec herdr agent attach "$name" --takeover
