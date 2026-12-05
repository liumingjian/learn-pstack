#!/bin/sh
# Experiment 001: what the pstack SessionStart hook emits under each switch.
# Runs the upstream hook script directly with throwaway HOME / config dirs,
# so nothing global is read or written. Usage: sh run.sh > results.txt
set -u
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
plugin=$(CDPATH='' cd -- "$here/../../upstream/plugins/pstack" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
hook="$plugin/hooks/session-start.sh"

run() { # $1 = case name, rest = command
  name=$1; shift
  out=$("$@" 2>&1); code=$?
  bytes=$(printf '%s' "$out" | wc -c | tr -d ' ')
  printf '### %s\nexit=%s bytes=%s\n' "$name" "$code" "$bytes"
  printf '%s\n' "$out" | head -3 | sed "s#$tmp#<tmp>#g; s#$plugin#<plugin>#g"
  printf '\n'
}

mkdir -p "$tmp/home" "$tmp/cc" "$tmp/proj/.claude" "$tmp/cc-off" "$tmp/cc-bad"
git -C "$tmp/proj" init -q
printf 'session hook: off\n' > "$tmp/cc-off/pstack-models.md"
printf 'session hook: off\n' > "$tmp/proj/.claude/pstack-models.md"
printf '\377\376garbage\n' > "$tmp/cc-bad/pstack-models.md"

E="env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME=$tmp/home CLAUDE_PLUGIN_ROOT=$plugin"

run "A claude, no sheet"                 $E CLAUDE_CONFIG_DIR="$tmp/cc" sh "$hook" claude
run "B claude, PSTACK_SESSION_HOOK=off"  $E CLAUDE_CONFIG_DIR="$tmp/cc" PSTACK_SESSION_HOOK=off sh "$hook" claude
run "C claude, user sheet hook off"      $E CLAUDE_CONFIG_DIR="$tmp/cc-off" sh "$hook" claude
run "D claude, project sheet hook off"   $E CLAUDE_CONFIG_DIR="$tmp/cc" CLAUDE_PROJECT_DIR="$tmp/proj" sh "$hook" claude
run "E claude, undecodable user sheet"   $E CLAUDE_CONFIG_DIR="$tmp/cc-bad" sh "$hook" claude
run "F codex, no sheet"                  $E CODEX_HOME="$tmp/home/.codex" sh "$hook" codex
run "G agy, no sheet (cwd=plugin root)"  sh -c "cd '$plugin' && $E sh ./hooks/session-start.sh agy"
run "H unknown runtime"                  $E sh "$hook" cursor
