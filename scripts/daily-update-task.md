# Daily update — Claude scheduled task (macOS)

Run by the Claude desktop app's local scheduled task `daily-update` (weekdays 09:00, "Solo en este ordenador", folder `~/Developer/dotfiles`). It replaced the `com.alex.daily-update` LaunchAgent on 2026-11-18. The dev LXC keeps its systemd timer (there is no Claude desktop app for Linux).

Talk to the owner in Spanish (Spain). Keep it short.

1. Run `bash scripts/daily-update.sh` in the foreground and wait for it (a few minutes). It writes only to `~/Library/Logs/daily-update.log`; it pulls dotfiles, runs `brew update` + `brew upgrade` (except casks that may ask for an admin password), `gentle-ai sync`, brings the `user:*` blocks of `~/.claude/CLAUDE.md` from dotfiles, restarts `engram serve` if it was upgraded and runs `brew cleanup`.
2. Read this run's part of the log: from the last line that starts with `=== ` to the end.
3. Report:
   - All fine: one line, for example "Actualización diaria: 4 paquetes (gentle-ai 1.2 → 1.3, …), gentle-ai sincronizado".
   - A `Needs password:` line: these casks were skipped on purpose because they may ask for an admin password. Give the owner that exact command to run in a terminal; it is not a failure.
   - Something failed (a `Problems:` line, or errors in the log): say what failed and why, from the log and read-only checks (`git -C ~/Developer/dotfiles status`, `brew outdated`, `brew doctor`, …), and propose the exact fix.
4. Never apply a fix that needs a password or sudo, discards or overwrites local changes (`git reset`, `git checkout --`, `git stash`, force pulls), uninstalls or deletes anything, without the owner's explicit OK in this session. Never upgrade the casks of the `Needs password:` line here: without a terminal brew can stop halfway and leave the app empty. `broken apps:` in `Problems:` means that already happened to an app: look for its backup in `/opt/homebrew/Caskroom/<name>/` and propose restoring it.
5. Then reconcile the board's scheduled tasks list (Task board section of your user CLAUDE.md, collection `schedules`), only rows with `where` `mac`: compare them with this app's local scheduled tasks (`~/.claude/scheduled-tasks/` and the app's `scheduled-tasks.json` under `~/Library/Application Support/Claude/claude-code-sessions/`: `cronExpression` or `fireAt`, `enabled`). Add missing rows, delete rows whose task is gone or whose one-off already ran, and refresh `when`, `next` and `status`, passing `if_version`. Mention it in the report only if rows changed. If ArtifactData is not available, say so in one line.
6. When you save to Engram (`mem_session_summary`, `mem_save`), pass `session_id` with the value of `$CLAUDE_CODE_SESSION_ID` (read it with `echo "$CLAUDE_CODE_SESSION_ID"`). Without it, the Engram hook adds the ID after auto mode has reviewed the call, and the call is blocked (Gentleman-Programming/engram#2231). If the save still fails, say so in one line and finish.
