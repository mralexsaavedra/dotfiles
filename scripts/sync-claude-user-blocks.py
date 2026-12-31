#!/usr/bin/env python3
"""Bring the owner's CLAUDE.md blocks from this repo to ~/.claude/CLAUDE.md.

Only `<!-- user:NAME -->` ... `<!-- /user:NAME -->` blocks are touched; everything else in the live
file belongs to `gentle-ai sync`. A live block that differs is replaced only when it matches an
older committed version (this machine is behind), and removed when the repo no longer has it.
Otherwise it holds a local edit: it is kept and reported, and the exit code is 1.

Usage: sync-claude-user-blocks.py [REPO] [LIVE_FILE]
"""
import os
import re
import subprocess
import sys
import tempfile

REPO_COPY = "claude-code/.claude/CLAUDE.md"
BLOCK = re.compile(r"<!-- user:([\w-]+) -->\n.*?<!-- /user:\1 -->", re.S)


def blocks(text):
    return {m.group(1): m.group(0) for m in BLOCK.finditer(text)}


def git(repo, *args):
    return subprocess.run(
        ["git", "-C", repo, *args], check=True, capture_output=True, text=True, encoding="utf-8"
    ).stdout


def committed_versions(repo, name):
    for commit in git(repo, "log", "--format=%H", "--diff-filter=AM", "--", REPO_COPY).split():
        block = blocks(git(repo, "show", f"{commit}:{REPO_COPY}")).get(name)
        if block:
            yield block


def write_atomically(path, text):
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, os.stat(path).st_mode & 0o777)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise


def main():
    repo = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Developer/dotfiles")
    live_path = sys.argv[2] if len(sys.argv) > 2 else os.path.expanduser("~/.claude/CLAUDE.md")
    wanted = blocks(git(repo, "show", f"HEAD:{REPO_COPY}"))
    with open(live_path, encoding="utf-8") as f:
        original = f.read()
    text, current, edited = original, blocks(original), []

    for name, block in wanted.items():
        if name not in current:
            text = text.rstrip("\n") + "\n\n" + block + "\n"
            print(f"CLAUDE.md: added user:{name}")
        elif current[name] != block:
            if current[name] in committed_versions(repo, name):
                text = text.replace(current[name], block)
                print(f"CLAUDE.md: updated user:{name}")
            else:
                edited.append(name)
    for name in current:
        if name in wanted:
            continue
        if current[name] in committed_versions(repo, name):
            text = text.replace("\n\n" + current[name], "").replace(current[name], "")
            print(f"CLAUDE.md: removed user:{name}")
        else:
            edited.append(name)

    if text != original:
        write_atomically(live_path, text)
    if edited:
        print(f"CLAUDE.md: local edits not in dotfiles, kept: {', '.join(edited)} (run make sync-ai and commit)")
    return 1 if edited else 0


if __name__ == "__main__":
    sys.exit(main())
