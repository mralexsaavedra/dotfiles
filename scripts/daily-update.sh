#!/bin/bash
# Unattended morning update, weekdays (macOS 09:00 Claude task, Linux 08:00 timer; on wake/boot if missed):
#   macOS: Claude desktop app scheduled task `daily-update` (scripts/daily-update-task.md), log ~/Library/Logs/daily-update.log
#   Linux: daily-update.timer systemd user unit, log ~/.local/state/daily-update.log
#   0. git pull --ff-only of ~/Developer/dotfiles, so skill and config changes made on the other machine
#      (Mac or the dev LXC) arrive here; a diverged or blocked pull is reported
#   1. brew update + upgrade (also updates gentle-ai, engram and gga from their taps);
#      casks that may ask for an admin password are skipped and listed ("Needs password: …")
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
manual_casks=()
CASK_CHECK="$DOTFILES/scripts/brew-cask-check.py"
if brew update; then
  outdated=$(brew outdated --quiet)
  before=$(printf '%s' "$outdated" | grep -c . || true)
  if [ "$before" -gt 0 ]; then
    echo "Outdated: $(echo "$outdated" | tr '\n' ' ')"
    brew upgrade --formula || problems+=("brew upgrade --formula (see log)")

    # Casks that may ask for an admin password are left for the owner: without a terminal brew can
    # stop halfway and leave the app empty. If the check itself fails, no cask is upgraded.
    casks=()
    while IFS= read -r cask; do [ -n "$cask" ] && casks+=("$cask"); done < <(brew outdated --cask --quiet)
    if [ ${#casks[@]} -gt 0 ]; then
      if admin=$(brew info --json=v2 --cask "${casks[@]}" | python3 "$CASK_CHECK" admin); then
        auto_casks=()
        for cask in "${casks[@]}"; do
          # brew prints tap casks as user/tap/name; the check prints the bare name
          if grep -qxF -- "${cask##*/}" <<< "$admin"; then
            manual_casks+=("$cask")
          else
            auto_casks+=("$cask")
          fi
        done
        if [ ${#auto_casks[@]} -gt 0 ]; then
          brew upgrade --cask "${auto_casks[@]}" || problems+=("brew upgrade --cask (see log)")
        fi
      else
        problems+=("cask check failed, no cask upgraded: ${casks[*]}")
      fi
    fi
    after=$(brew outdated --quiet | grep -c . || true)
    upgraded=$((before > after ? before - after : 0))
  fi
else
  problems+=("brew update")
fi

# 1b. apps that a failed upgrade left empty or missing; brew does not report them
if [ "$(uname -s)" = Darwin ]; then
  # shellcheck disable=SC2046  # one argument per cask name
  if broken=$(brew info --json=v2 --cask $(brew list --cask) | python3 "$CASK_CHECK" broken); then
    [ -n "$broken" ] && problems+=("broken apps: $(echo "$broken" | tr '\n' ' ')")
  else
    problems+=("broken apps check")
  fi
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
[ "$upgraded" -eq 0 ] && [ ${#manual_casks[@]} -eq 0 ] && summary="Todo al día · gentle-ai sincronizado"
[ ${#manual_casks[@]} -gt 0 ] && echo "Needs password: brew upgrade --cask ${manual_casks[*]}"
[ ${#problems[@]} -gt 0 ] && echo "Problems: $(printf '%s; ' "${problems[@]}")"
echo "Done: $summary"
