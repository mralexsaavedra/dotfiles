---
name: cerrar
description: "Trigger: /cerrar, 'cierra la tarea', 'cierra el ticket', 'llévala a review', and 'aprobada' or 'mergeada' about the user's own PR. In a repo with the sp-* skills, takes finished work to review with one yes, then to master with another. Not for closing a PR or a session, and not for PROD."
metadata:
  author: mralexsaavedra
  version: "1.0"
---

## Purpose

The repo's `sp-*` skills each do one step and each asks. This skill runs them in order and gathers their questions into one plan per phase. It adds no procedure of its own: read each `sp-*` skill and follow it. This file decides only the order and what a yes covers.

This repo is public: never write names, channels, IDs or internal URLs into this skill.

## Before anything

- The repo must have `skills/sp-pr/SKILL.md`. Missing → say this skill does not cover the repo and stop.
- Work in the ticket's own worktree. Only the cleanup of `sp-post-merge` runs from the main checkout.
- Look for a hold on the ticket or PR in the saved notes ("do not merge before…"). Quote it at the top of the plan. While it is active, phase 1 runs as usual and phase 2 does nothing: quote the hold and ask only whether to lift it.
- Find the phase from facts, not from memory: `git status`, `gh pr view --json number,isDraft,reviewDecision,mergeable,mergedAt`, and the ticket status.

| State | Phase |
| --- | --- |
| No PR, or a draft PR | 1. To review |
| PR ready, not approved | Report what is missing. Resume phase 1 where it stopped |
| PR approved, not merged | 2. To master |
| PR merged | 2, from the cleanup on |

## What a yes covers

- A yes covers the lines of the plan it answers, for this ticket and this PR only. It never carries over to the next phase or ticket.
- This plan is what makes one yes enough where a `sp-*` skill or a saved preference asks for its own (a Jira transition, for example). That holds only if the plan **names** the action: ticket key, current status → new status. An action the plan did not name needs its own yes.
- If the user strikes a line ("sin Jira"), do the rest and leave that one out.
- Where this file and a `sp-*` skill disagree, this file wins, except on their safety stops: hooks, unmerged branches, unpublished commits, PROD.
- Always asked on its own: the exact text of a Slack message, the merge, and anything in PROD.
- Within an approved plan, do not stop to ask or announce each step. Do every step the tools allow instead of handing it back to the user.

## Phase 1: to review

1. **Look.** Read the diff against `origin/master` and the ticket. Run the targeted lint and tests of the affected workspaces. Red → fix it, or report it and stop if the fix changes what the ticket asked for.
2. **Show the plan** in plain Spanish, one line per action, with real values, and ask one question:
   - Commit: files and message. Name unrelated changes in the worktree; they stay uncommitted.
   - Rebase onto `origin/master`, if the branch is behind.
   - Version of each workspace it releases, current → new (`sp-publish`; read the current one from `origin/master`), and its CHANGELOG entry (`sp-changelog`).
   - Push and PR: title. Everything goes in this one PR; do not propose splitting it.
   - Fix CI and review comments within the ticket's scope, with Auto-fix on when the app has it.
   - Jira: comment with the PR link, status → Code Review, assigned to the reviewer.
   - Reviewer to request on GitHub. Not named → put a suggestion in the plan, from who reviewed the latest PRs. A plain yes accepts it.
3. **After the yes**, in this order:
   1. Commit the change, with the version bump and lockfile as `sp-publish` says.
   2. Rebase (`git rebase --autostash`, which keeps the unrelated changes) and re-run the targeted tests. It goes before the review because a force-push dismisses approvals. Use `--force-with-lease`, never `--force`.
   3. Follow `sp-pr` from the push to the Jira step, then request the review on GitHub.
   4. Ready for review and Jira only with green checks. A failing job the user agreed to go on without counts as green for both.
4. **CI.** Wait in the background and end the turn; do not poll. A failure in scope → fix, push, continue. Report instead of fixing when the same cause has failed three times, the fix would change behaviour the ticket did not ask for, or the failing job covers an app the diff cannot affect. In that last case, say so and offer to go on without it.
5. **Slack.** With the ticket in Code Review, draft the review request as `sp-pr` describes and show the exact text. This is the second and last question of the phase. If the user left Jira out, there is no message to reply to: skip Slack and say so in the report.

## Phase 2: to master

Starts when the PR is approved. Check it with `reviewDecision`; do not take it from the message.

1. Conflicts with `master` → explain that the rebase dismisses the approval, and ask. Only behind, with no conflicts → do not rebase.
2. **Ask once**, naming each line:
   - merge the PR (squash);
   - delete its branch and worktree (`sp-post-merge`); if it holds uncommitted or gitignored files, list them here and say what you suggest doing with each. The answer settles the stop that `sp-post-merge` makes for uncommitted changes;
   - Jira: ticket, current status → Release, and its story (key, current → new) if it applies;
   - the reactions on the review message, by name: approved, merged, and DEV once the deploy is green.

   "Aprobada, mergea" is the yes for the merge only: merge once the checks are green, then ask for the other lines together. "Mergeada" → confirm `mergedAt` and ask for the other lines.
3. **After the yes**, merge and follow `sp-post-merge`.
4. Wait for the DEV deploy in the background, then add its reaction. Red → report it, no reaction.
5. When the PR releases an app, say in the report that `sp-deploy-prod` is the next step. Do not ask about it or start it.

## Report

Three lines at most: what is done (PR, version, ticket status, links), what is pending and on whom, and what failed or was skipped. Say which checks were not run. Everything merged and clean → say the session can be archived.
