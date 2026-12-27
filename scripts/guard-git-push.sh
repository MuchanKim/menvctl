#!/usr/bin/env python3
"""PreToolUse hook for Antigravity: blocks destructive git pushes and direct
pushes to protected branches (main / master).

Uses Python's shlex with punctuation parsing so quoted arguments containing
spaces or shell operators (e.g. git -C "/my dir" push, git commit -m "a && git
push --force") are tokenized accurately without false positives or bypasses.
"""

from __future__ import annotations

import json
import os
import shlex
import sys


PROTECTED_DESTS = {"main", "master", "refs/heads/main", "refs/heads/master"}
GIT_GLOBAL_VALUE_OPTS = {
    "-C",
    "-c",
    "--git-dir",
    "--work-tree",
    "--namespace",
    "--config-env",
    "--exec-path",
}
PUSH_VALUE_OPTS = {"--receive-pack", "--exec", "-o", "--push-option"}
SEPARATORS = {"&&", "||", ";", "|", "&", "(", ")", "\n"}


def deny(reason: str) -> None:
    print(json.dumps({"decision": "deny", "reason": reason}))
    sys.exit(0)


def split_segments(cmd: str) -> list[list[str]]:
    # Normalize backticks outside quotes into standalone subshell boundaries by
    # replacing them with semicolons only when unquoted, then lex with shlex.
    buf: list[str] = []
    in_single = False
    in_double = False
    escaped = False
    for ch in cmd:
        if escaped:
            buf.append(ch)
            escaped = False
            continue
        if ch == "\\" and not in_single:
            buf.append(ch)
            escaped = True
            continue
        if ch == "'" and not in_double:
            in_single = not in_single
            buf.append(ch)
            continue
        if ch == '"' and not in_single:
            in_double = not in_double
            buf.append(ch)
            continue
        if ch == "`" and not in_single:
            buf.append(" ; ")
            continue
        buf.append(ch)
    cleaned = "".join(buf)

    lexer = shlex.shlex(cleaned, posix=True, punctuation_chars=";&|()")
    lexer.whitespace_split = False
    lexer.commenters = ""
    try:
        tokens = list(lexer)
    except ValueError:
        # Unterminated quote: fall back to whitespace split so malformed shell
        # strings do not crash the hook.
        tokens = cleaned.split()

    segments: list[list[str]] = []
    current: list[str] = []
    for tok in tokens:
        if tok in SEPARATORS or tok == "$":
            if current:
                segments.append(current)
                current = []
            continue
        # Handle tokens like "$(git" if punctuation splitting left a prefix.
        if tok.startswith("$("):
            if current:
                segments.append(current)
                current = []
            rest = tok[2:]
            if rest:
                current.append(rest)
            continue
        current.append(tok)
    if current:
        segments.append(current)
    return segments


def inspect_segment(tokens: list[str]) -> str | None:
    idx = 0
    n = len(tokens)
    while idx < n:
        tok = tokens[idx]
        if tok in {"command", "env", "sudo"}:
            idx += 1
            continue
        if "=" in tok and not tok.startswith("-"):
            idx += 1
            continue
        break
    if idx >= n:
        return None

    if os.path.basename(tokens[idx]) != "git":
        return None
    idx += 1

    # Locate git subcommand past global options.
    subcmd = ""
    while idx < n:
        tok = tokens[idx]
        if tok in GIT_GLOBAL_VALUE_OPTS:
            idx += 2
        elif tok.startswith("-"):
            idx += 1
        else:
            subcmd = tok
            idx += 1
            break

    if subcmd != "push":
        return None

    positional = 0
    end_of_opts = False
    while idx < n:
        tok = tokens[idx]
        idx += 1

        if not end_of_opts:
            if tok == "--":
                end_of_opts = True
                continue
            if tok in {
                "--force",
                "--force-with-lease",
                "--force-if-includes",
                "--mirror",
                "-f",
            } or tok.startswith(("--force=", "--force-with-lease=")):
                return f"Blocked by git-push-guard: destructive push ({tok}) is not allowed."
            if tok == "--repo":
                positional += 1
                idx += 1
                continue
            if tok.startswith("--repo="):
                positional += 1
                continue
            if tok in PUSH_VALUE_OPTS:
                idx += 1
                continue
            # Combined short flags containing -f (e.g. -uf, -4f, -6f), excluding
            # -o<option> push-option values.
            if (
                tok.startswith("-")
                and not tok.startswith("--")
                and not tok.startswith("-o")
                and "f" in tok[1:]
            ):
                return f"Blocked by git-push-guard: force push flag ({tok}) is not allowed."
            if tok.startswith("-"):
                continue

        positional += 1
        if positional >= 2 or ":" in tok:
            if tok.startswith("+"):
                return f"Blocked by git-push-guard: forced refspec ({tok}) is not allowed."
            dest = tok.rsplit(":", 1)[-1]
            if dest in PROTECTED_DESTS:
                return f"Blocked by git-push-guard: direct push to protected branch ({dest}) is not allowed."

    return None


def main() -> None:
    try:
        payload = json.load(sys.stdin)
    except Exception:
        print("{}")
        return

    cmd = (
        payload.get("toolCall", {})
        .get("args", {})
        .get("CommandLine", "")
    )
    if not isinstance(cmd, str) or not cmd.strip():
        print("{}")
        return

    for segment in split_segments(cmd):
        reason = inspect_segment(segment)
        if reason:
            deny(reason)

    print("{}")


if __name__ == "__main__":
    main()
