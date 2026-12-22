#!/bin/bash
# Unattended morning update, weekdays (macOS 09:00 Claude task, Linux 08:00 timer; on wake/boot if missed):
#   macOS: Claude desktop app scheduled task `daily-update` (scripts/daily-update-task.md), log ~/Library/Logs/daily-update.log
#   Linux: daily-update.timer systemd user unit, log ~/.local/state/daily-update.log
#   0. git pull --ff-only of ~/Developer/dotfiles, so skill and config changes made on the other machine
#      (Mac or the dev LXC) arrive here; a diverged or blocked pull is reported
#   1. brew update + upgrade (also updates gentle-ai, engram and gga from their taps)
#   2. gentle-ai sync, then the `user:*` blocks of CLAUDE.md from dotfiles (local edits are kept and reported)
#   3. restart `engram serve` when the running daemon is older than the installed binary
#   4. brew cleanup
# Ends with a summary line in the log ("Done: …", plus "Problems: …" on failure); on macOS the
# Claude scheduled task reads it and reports.
# For the interactive version with Brewfile dump, use `make update`.

set -uo pipefail
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export HOMEBREW_NO_ENV_HINTS=1

if [ "$(uname -s)" = Darwin ]; then
  LOG="$HOME/Library/Logs/daily-update.log"
else
  LOG="${XDG_STATE_HOME:-$HOME/.local/state}/daily-update.log"
  mkdir -p "$(dirname "$LOG")"
fi
exec >> "$LOG" 2>&1
echo "=== $(date '+%Y-%m-%d %H:%M:%S') daily update ==="

problems=()

# 0. dotfiles (skills, Claude config and bin/ are symlinked from here)
DOTFILES="$HOME/Developer/dotfiles"
if [ -d "$DOTFILES/.git" ]; then
  git -C "$DOTFILES" pull --ff-only --quiet || problems+=("dotfiles pull (diverged or local changes in the way)")
fi

# 1. Homebrew
upgraded=0
if brew update; then
  outdated=$(brew outdated --quiet)
  upgraded=$(printf '%s' "$outdated" | grep -c . || true)
  if [ "$upgraded" -gt 0 ]; then
    echo "Outdated: $(echo "$outdated" | tr '\n' ' ')"
    # Casks that need an admin password fail without a terminal; the rest still upgrade.
    brew upgrade || problems+=("brew upgrade (see log)")
  fi
else
  problems+=("brew update")
fi

# 2. gentle-ai
if command -v gentle-ai >/dev/null; then
  gentle-ai sync || problems+=("gentle-ai sync")
fi

# 2b. the owner's `user:*` blocks of CLAUDE.md, which gentle-ai sync leaves alone
if [ -d "$DOTFILES/.git" ] && [ -f "$HOME/.claude/CLAUDE.md" ]; then
  python3 "$DOTFILES/scripts/sync-claude-user-blocks.py" "$DOTFILES" || problems+=("CLAUDE.md user blocks (see log)")
fi

# 3. engram daemon running an older version than the installed binary
if command -v engram >/dev/null && pgrep -f 'engram serve' >/dev/null; then
  installed=$(engram --version 2>/dev/null | awk '{print $2}')
  running=$(curl -s --max-time 3 http://127.0.0.1:7437/health | jq -r '.version // empty' 2>/dev/null)
  if [ -n "$installed" ] && [ -n "$running" ] && [ "$installed" != "$running" ]; then
    echo "Restarting engram serve: $running -> $installed"
    pkill -TERM -f 'engram serve'
    for _ in $(seq 1 20); do pgrep -f 'engram serve' >/dev/null || break; sleep 0.5; done
    nohup engram serve >/dev/null 2>&1 &
  fi
fi

# 4. Cleanup
brew cleanup >/dev/null 2>&1 || true

# Summary
summary="$upgraded paquete(s) actualizados · gentle-ai sincronizado"
[ "$upgraded" -eq 0 ] && summary="Todo al día · gentle-ai sincronizado"
[ ${#problems[@]} -gt 0 ] && echo "Problems: ${problems[*]}"
echo "Done: $summary"
