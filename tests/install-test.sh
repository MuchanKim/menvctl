#!/bin/bash
# End-to-end check of Antigravity plugin install, hook guard, update notice,
# update, capture, and release with macOS's bash 3.2.
# Usage: tests/install-test.sh

set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

export HOME="$WORK_DIR/home"
export XDG_STATE_HOME="$HOME/.local/state"
export GIT_CONFIG_GLOBAL="$WORK_DIR/gitconfig"
git config --global user.name test
git config --global user.email test@example.com
git config --global init.defaultBranch main
mkdir -p "$HOME" "$WORK_DIR/bin"

cat >"$WORK_DIR/bin/gh" <<'EOF'
#!/bin/bash
# Stub: logged in; "release create" records its arguments and notes.
case "$1 $2" in
  "auth status") exit 0 ;;
  "release create") { printf 'ARGS %s\n' "$*"; cat; } >>"$HOME/.stub-gh-releases" ;;
  *) echo "unexpected: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$WORK_DIR/bin/gh"
export PATH="$WORK_DIR/bin:$PATH"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
STEP=0
STEPS="$(grep -c "^step " "${BASH_SOURCE[0]}")"
step() { STEP=$((STEP + 1)); printf "  [%2d/%d] %s\n" "$STEP" "$STEPS" "$1"; }
state() { jq -r "$1" "$XDG_STATE_HOME/menvctl/state.json"; }

# --- Static plugin & hook validation ---
step "Validate plugin manifest, hooks.json, skills, and reviewer agent"
jq -e '.name == "menvctl"' "$REPO_ROOT/plugin.json" >/dev/null || fail "invalid plugin.json"
jq -e '.["git-push-guard"].PreToolUse[0].matcher == "run_command"' "$REPO_ROOT/hooks.json" >/dev/null || fail "invalid hooks.json"
[[ -f "$REPO_ROOT/rules/AGENTS.md" ]] || fail "missing rules/AGENTS.md"
[[ -f "$REPO_ROOT/AGENTS.md" ]] || fail "missing root AGENTS.md"
[[ -f "$REPO_ROOT/agents/code-reviewer.md" ]] || fail "missing agents/code-reviewer.md"
grep -qxF 'tools: [read_file]' "$REPO_ROOT/agents/code-reviewer.md" || fail "code-reviewer must be strictly read-only"
[[ -x "$REPO_ROOT/scripts/guard-git-push.sh" ]] || fail "guard-git-push.sh not executable"

for skill_dir in "$REPO_ROOT"/skills/*/; do
  skill_name="$(basename "$skill_dir")"
  skill_md="$skill_dir/SKILL.md"
  [[ -f "$skill_md" ]] || fail "missing $skill_md"
  grep -qxF "name: $skill_name" "$skill_md" || fail "frontmatter name mismatch in $skill_md"
  grep -qE '^description:' "$skill_md" || fail "missing description in $skill_md"
done

step "Unit test scripts/guard-git-push.sh"
run_guard() {
  jq -cn --arg cmd "$1" '{toolCall: {name: "run_command", args: {CommandLine: $cmd}}}' |
    (cd "$REPO_ROOT" && ./scripts/guard-git-push.sh)
}
assert_denied() {
  local out
  out="$(run_guard "$1")"
  [[ "$(jq -r '.decision // empty' <<<"$out")" == "deny" ]] || fail "guard allowed dangerous command: $1 (got: $out)"
}
assert_allowed() {
  local out
  out="$(run_guard "$1")"
  [[ -z "$(jq -r '.decision // empty' <<<"$out")" ]] || fail "guard blocked safe command: $1 (got: $out)"
}

assert_denied "git push --force"
assert_denied "git push -f origin feat/1"
assert_denied "git push -uf origin feat/1"
assert_denied "git push --force-with-lease origin feat/1"
assert_denied "git push --mirror origin"
assert_denied "git push origin main"
assert_denied "git push origin master"
assert_denied "git push origin HEAD:main"
assert_denied "git push origin refs/heads/main"
assert_denied "git push origin :main"
assert_denied "git push origin +feat/1"
assert_denied "git -C /tmp/repo push origin main"
assert_denied 'git -C "/Users/my name/repo" push origin main'
assert_denied 'git -c user.name="Jane Doe" push --force origin feat/1'
assert_denied "(git push --force)"
assert_denied '$(git push origin main)'
assert_denied '`git push origin main`'
assert_denied "git push -4f origin feat/1"
assert_denied "git push -6f origin feat/1"
assert_denied "git push --repo=origin main"
assert_denied "echo ok && git push origin master"

assert_allowed "git status"
assert_allowed "git push origin feat/142-offline-sync"
assert_allowed "git push -u origin feat/142-offline-sync"
assert_allowed "git push origin v2.0.0"
assert_allowed "git push -ofoo origin feat/1"
assert_allowed 'git commit -m "push to main"'
assert_allowed 'git commit -m "fix: guard && git push --force"'
assert_allowed "menvctl release 2.0.0"

# Release v1.0.0 from a copy of the working tree into a throwaway bare origin.
SRC="$WORK_DIR/src"
rsync -a --exclude .git "$REPO_ROOT/" "$SRC/"
awk '/^## \[[0-9]/ { exit } { print }' "$SRC/CHANGELOG.md" >"$SRC/c.tmp" && mv "$SRC/c.tmp" "$SRC/CHANGELOG.md"
git -C "$SRC" init -q
git -C "$SRC" add -A
git -C "$SRC" commit -qm v1.0.0
git -C "$SRC" tag v1.0.0
git clone -q --bare "$SRC" "$WORK_DIR/origin.git"
git -C "$SRC" remote add origin "$WORK_DIR/origin.git"

REPO="$HOME/menvctl"
git clone -q "$WORK_DIR/origin.git" "$REPO"
INSTALL="$REPO/menvctl"
PLUGIN_LINK="$HOME/.gemini/config/plugins/menvctl"

# Pre-existing plugin directory (must be backed up), v1 legacy repo links (must be unlinked),
# and user-owned entries (must stay untouched).
mkdir -p "$PLUGIN_LINK" "$HOME/.agents/skills" "$HOME/.claude/skills" "$HOME/.codex" "$WORK_DIR/elsewhere"
printf 'old\n' >"$PLUGIN_LINK/old.txt"
ln -s "$REPO/skills/swiftui-pro" "$HOME/.agents/skills/swiftui-pro"
ln -s "$REPO/skills/result-brief" "$HOME/.claude/skills/result-brief"
ln -s "$REPO/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
ln -s "$REPO/codex/AGENTS.md" "$HOME/.codex/AGENTS.md"
ln -s "$WORK_DIR/elsewhere" "$HOME/.agents/skills/not-ours"
mkdir -p "$HOME/.agents/skills/own-dir"

# --- v1.0.0 install ---
step "Simulated v1.0.0: first install and v1 legacy cleanup"
/bin/bash "$INSTALL" --yes >"$WORK_DIR/install.log"

[[ "$(readlink "$PLUGIN_LINK")" == "$REPO" ]] || fail "plugin not linked to repo"
ls -d "$HOME"/.menvctl-backup/*/.gemini/config/plugins/menvctl >/dev/null || fail "existing plugin dir not backed up"
[[ -L "$HOME/.agents/skills/swiftui-pro" || -L "$HOME/.claude/skills/result-brief" ]] && fail "legacy skill links left"
[[ -L "$HOME/.claude/CLAUDE.md" || -L "$HOME/.codex/AGENTS.md" ]] && fail "legacy rules links left"
[[ -L "$HOME/.agents/skills/not-ours" && -d "$HOME/.agents/skills/own-dir" ]] || fail "user-owned entries removed"
grep -qF 'menvctl" check' "$HOME/.zshrc" || fail "update notice not added"
[[ "$(state .version)" == v1.0.0 ]] || fail "state version"
[[ "$(state .choices.plugin)" == 1 && "$(state .choices.notice)" == 1 ]] || fail "state choices"
[[ "$(readlink "$HOME/.local/bin/menvctl")" == "$INSTALL" ]] || fail "menvctl not linked into ~/.local/bin"
MENVCTL="$HOME/.local/bin/menvctl"

step "Second run is idempotent and migrates v1 state.json"
snapshot() {
  cat "$HOME/.zshrc"
  printf '%s -> %s\n' "$PLUGIN_LINK" "$(readlink "$PLUGIN_LINK")"
  printf '%s -> %s\n' "$MENVCTL" "$(readlink "$MENVCTL")"
}
before="$(snapshot)"
# Simulate a v1 state file without choices.plugin.
printf '{"version":"v1.0.0","choices":{"claude":1,"rules":1,"settings":1,"antigravity":1,"notice":1,"excluded_skills":[]},"plugins":{"claude":[]},"claude_settings":{}}\n' \
  >"$XDG_STATE_HOME/menvctl/state.json"
/bin/bash "$MENVCTL" --yes >"$WORK_DIR/again.log"
[[ "$(state '.choices | has("claude")')" == false && "$(state 'has("plugins")')" == false ]] ||
  fail "legacy v1 keys kept in state.json"
[[ "$(state .choices.plugin)" == 1 && "$(state .choices.notice)" == 1 ]] || fail "v1 state migration failed"
[[ "$(snapshot)" == "$before" ]] || fail "second run changed state"
grep -qE '^  [+-] ' "$WORK_DIR/again.log" && fail "second run planned changes"

# Regression: ~/.agents/skills symlinked to ~/.claude/skills (alias directory)
# with a legacy repo skill link must unlink cleanly without crashing.
mv "$HOME/.agents/skills" "$HOME/.agents/skills.real"
ln -s "$HOME/.claude/skills" "$HOME/.agents/skills"
ln -s "$REPO/skills/swiftui-pro" "$HOME/.claude/skills/swiftui-pro"
/bin/bash "$MENVCTL" --yes >"$WORK_DIR/alias-cleanup.log"
[[ ! -L "$HOME/.claude/skills/swiftui-pro" ]] || fail "legacy skill link left behind through aliased ~/.agents/skills"
rm "$HOME/.agents/skills"
mv "$HOME/.agents/skills.real" "$HOME/.agents/skills"

# --- v1.1.0 update ---
step "Simulated v1.1.0: update notice and update"
mkdir -p "$SRC/skills/demo-skill"
printf -- '---\nname: demo-skill\ndescription: Demo skill.\n---\n' >"$SRC/skills/demo-skill/SKILL.md"
awk '{ print } /^## \[Unreleased\]/ { print "\n## [1.1.0] - 2026-12-28\n\n- Added demo-skill." }' \
  "$SRC/CHANGELOG.md" >"$SRC/c.tmp" && mv "$SRC/c.tmp" "$SRC/CHANGELOG.md"
git -C "$SRC" add -A
git -C "$SRC" commit -qm "Add demo-skill"
git -C "$SRC" tag v1.1.0
git -C "$SRC" push -q origin HEAD:main --tags

wait_for_cache() {
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    [[ "$(cat "$XDG_STATE_HOME/menvctl/latest-release" 2>/dev/null)" == "$1" ]] && return 0
    sleep 0.5
  done
  return 1
}

/bin/bash "$MENVCTL" check >/dev/null
wait_for_cache v1.1.0 || fail "release cache not refreshed"
/bin/bash "$MENVCTL" check | grep -qF "v1.1.0 is available" || fail "update notice not shown"

/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update.log" 2>&1
grep -qF "Added demo-skill." "$WORK_DIR/update.log" || fail "release notes not shown"
grep -qF "## [1.0.0]" "$WORK_DIR/update.log" && fail "installed release notes repeated"
[[ -f "$PLUGIN_LINK/skills/demo-skill/SKILL.md" ]] || fail "new skill not visible through plugin link"
[[ "$(state .version)" == v1.1.0 ]] || fail "state version after update"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown after update"
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "second update not a no-op"

step "Local-only and prerelease tags are ignored"
git -C "$REPO" tag v9.0.0
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "update took a local-only tag"
git -C "$REPO" tag -d v9.0.0 >/dev/null

git -C "$SRC" tag v1.2.0-rc.1
git -C "$SRC" push -q origin --tags
rm -f "$XDG_STATE_HOME/menvctl/latest-release"
/bin/bash "$MENVCTL" check >/dev/null
wait_for_cache v1.1.0 || fail "prerelease treated as latest"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown for prerelease"
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "update took prerelease"

step "Reconfigure: plugin and notice off, then plugin back on"
printf 'n\nn\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/reconf-off.log"
[[ ! -L "$PLUGIN_LINK" ]] || fail "plugin link kept when turned off"
grep -qF 'menvctl" check' "$HOME/.zshrc" && fail "update notice left in .zshrc"
ls "$HOME"/.menvctl-backup/*/.zshrc >/dev/null || fail ".zshrc not backed up"
[[ "$(state .choices.plugin)" == 0 && "$(state .choices.notice)" == 0 ]] || fail "off choices not saved"
/bin/bash "$MENVCTL" </dev/null >"$WORK_DIR/reconf-keep.log"
grep -qF "Using saved choices" "$WORK_DIR/reconf-keep.log" || fail "saved choices ignored"
[[ ! -L "$PLUGIN_LINK" ]] || fail "plugin relinked while off"

printf 'y\nn\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/reconf-on.log"
[[ "$(readlink "$PLUGIN_LINK")" == "$REPO" ]] || fail "plugin not relinked"
[[ "$(state .choices.plugin)" == 1 ]] || fail "plugin on not saved"

step "Declined update rolls back and in-place update on main stays on main"
git -C "$SRC" commit -q --allow-empty -m "Release v1.2.0"
git -C "$SRC" tag v1.2.0
git -C "$SRC" push -q origin HEAD:main --tags
installed_head="$(git -C "$REPO" rev-parse HEAD)"

printf 'v1.2.0\n' >"$XDG_STATE_HOME/menvctl/latest-release"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown while turned off"

printf 'n\n' | /bin/bash "$MENVCTL" update >"$WORK_DIR/declined.log"
[[ "$(git -C "$REPO" rev-parse HEAD)" == "$installed_head" ]] || fail "declined update did not roll back"
[[ "$(state .version)" == v1.1.0 ]] || fail "declined update changed recorded version"

git -C "$REPO" branch v1.2.0 "$installed_head"
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update-1.2.log"
[[ "$(git -C "$REPO" rev-parse HEAD)" == "$(git -C "$SRC" rev-parse 'v1.2.0^{commit}')" ]] ||
  fail "branch shadowed release tag"
[[ "$(state .version)" == v1.2.0 ]] || fail "state version after v1.2.0"

git -C "$REPO" checkout -q main
git -C "$REPO" pull -q --ff-only origin main
git -C "$SRC" commit -q --allow-empty -m "Release v1.3.0"
git -C "$SRC" tag v1.3.0
git -C "$SRC" push -q origin HEAD:main --tags
git -C "$REPO" pull -q --ff-only origin main
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update-1.3.log"
[[ "$(git -C "$REPO" symbolic-ref -q --short HEAD)" == main ]] || fail "in-place update left main"
[[ "$(state .version)" == v1.3.0 ]] || fail "state version after v1.3.0"

# --- capture and release on an authoring machine ---
step "capture: hand-installed Antigravity skills"
export HOME="$WORK_DIR/author-home"
export XDG_STATE_HOME="$HOME/.local/state"
mkdir -p "$HOME/.agents/skills" "$HOME/.gemini/config/skills"
AUTHOR="$HOME/menvctl"
AUTHOR_STATE="$XDG_STATE_HOME/menvctl/state.json"
git clone -q "$WORK_DIR/origin.git" "$AUTHOR"
/bin/bash "$AUTHOR/menvctl" --yes >/dev/null 2>&1

mkdir -p "$HOME/.agents/skills/my-skill" "$HOME/.agents/skills/tool-skill/.git" "$HOME/.gemini/config/skills/gem-skill"
printf -- '---\nname: my-skill\ndescription: Mine.\n---\n' >"$HOME/.agents/skills/my-skill/SKILL.md"
printf -- '---\nname: tool-skill\ndescription: Tool.\n---\n' >"$HOME/.agents/skills/tool-skill/SKILL.md"
printf -- '---\nname: gem-skill\ndescription: Gem.\n---\n' >"$HOME/.gemini/config/skills/gem-skill/SKILL.md"
mkdir -p "$WORK_DIR/projects/ext-skill"
printf -- '---\nname: ext-skill\ndescription: Ext.\n---\n' >"$WORK_DIR/projects/ext-skill/SKILL.md"
ln -s "$WORK_DIR/projects/ext-skill" "$HOME/.agents/skills/ext-skill"

/bin/bash "$AUTHOR/menvctl" capture --yes >"$WORK_DIR/capture.log" 2>&1
[[ -f "$AUTHOR/skills/my-skill/SKILL.md" && -f "$AUTHOR/skills/gem-skill/SKILL.md" && -f "$AUTHOR/skills/ext-skill/SKILL.md" ]] ||
  fail "captured skills not copied into repo"
[[ ! -e "$AUTHOR/skills/tool-skill" ]] || fail "tool-owned skill captured"
ls -d "$HOME"/.menvctl-backup/*/.agents/skills/my-skill >/dev/null || fail "my-skill original not backed up"
ls -d "$HOME"/.menvctl-backup/*/.gemini/config/skills/gem-skill >/dev/null || fail "gem-skill original not backed up"
ls -d "$HOME"/.menvctl-backup/*/.agents/skills/ext-skill >/dev/null || fail "ext-skill link not backed up"
[[ -f "$WORK_DIR/projects/ext-skill/SKILL.md" ]] || fail "capture modified external project"

# n leaves the skill untouched and offers it again.
mkdir -p "$HOME/.agents/skills/other-skill"
printf -- '---\nname: other-skill\ndescription: Other.\n---\n' >"$HOME/.agents/skills/other-skill/SKILL.md"
output="$(printf 'n\n' | /bin/bash "$AUTHOR/menvctl" capture)"
grep -qF "No items added" <<<"$output" || fail "n did not skip"
[[ ! -e "$AUTHOR/skills/other-skill" && -f "$HOME/.agents/skills/other-skill/SKILL.md" ]] || fail "skipped skill moved"
output="$(printf 'n\n' | /bin/bash "$AUTHOR/menvctl" capture)"
grep -qF "Skill other-skill" <<<"$output" || fail "skipped skill not offered again"
rm -rf "$HOME/.agents/skills/other-skill"

# Conflicting same-name skill is refused and preserved.
mkdir -p "$AUTHOR/skills/dup-skill" "$HOME/.agents/skills/dup-skill"
printf -- '---\nname: dup-skill\ndescription: Repo.\n---\nRepo\n' >"$AUTHOR/skills/dup-skill/SKILL.md"
printf -- '---\nname: dup-skill\ndescription: Local.\n---\nLocal\n' >"$HOME/.agents/skills/dup-skill/SKILL.md"
/bin/bash "$AUTHOR/menvctl" capture --yes >"$WORK_DIR/capture-dup.log" 2>&1
grep -qF "skills/dup-skill already holds a different skill" "$WORK_DIR/capture-dup.log" || fail "conflict not reported"
grep -qF "Local" "$HOME/.agents/skills/dup-skill/SKILL.md" || fail "conflicting local skill lost"
rm -rf "$HOME/.agents/skills/dup-skill" "$AUTHOR/skills/dup-skill"

step "release: refuses old versions, no changes, secrets, failing checks; drafts CHANGELOG"
remote_tag() { git -C "$AUTHOR" ls-remote --tags origin "refs/tags/$1"; }
refused() {
  local message="$1" output
  shift
  if output="$("$@" 2>&1)"; then return 1; fi
  grep -qF "$message" <<<"$output"
}
refused "is not newer than" /bin/bash "$AUTHOR/menvctl" release 1.3.0 || fail "released old version"

git clone -q "$WORK_DIR/origin.git" "$WORK_DIR/clean-clone"
refused "Nothing changed since v1.3.0" /bin/bash "$WORK_DIR/clean-clone/menvctl" release 1.3.1 ||
  fail "no-op release not refused"
[[ -z "$(git -C "$WORK_DIR/clean-clone" status --porcelain)" ]] || fail "refused release modified files"

# Draft CHANGELOG from git diff: added skills, removed/renamed skill, edited agent and rule.
git -C "$AUTHOR" mv skills/demo-skill skills/renamed-skill
printf '\n- Keep reviews tight.\n' >>"$AUTHOR/rules/AGENTS.md"
printf '\n<!-- tweak -->\n' >>"$AUTHOR/agents/code-reviewer.md"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.4.0 </dev/null >"$WORK_DIR/notes.log" 2>&1
grep -qF "one was written from the changes since v1.3.0" "$WORK_DIR/notes.log" || fail "missing notes not generated"
notes="$(awk '/^## \[1\.4\.0\]/ { found = 1; next } found && /^## \[/ { exit } found' "$AUTHOR/CHANGELOG.md")"
for expected in '### Added' '- Skill `my-skill`' '- Skill `gem-skill`' '- Skill `ext-skill`' '- Skill `renamed-skill`' \
  '### Removed' '- Skill `demo-skill`' \
  '### Changed' '- Agent `code-reviewer` updated' '- `rules/AGENTS.md`'; do
  grep -qxF -- "$expected" <<<"$notes" || fail "generated notes lack: $expected (got: $notes)"
done
[[ -z "$(remote_tag v1.4.0)" ]] || fail "generating notes published something"

MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.4.0 </dev/null >/dev/null 2>&1
[[ "$(grep -c '^## \[1\.4\.0\]' "$AUTHOR/CHANGELOG.md")" == 1 ]] || fail "notes generated twice"

# Secret scans and failing test gate.
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/leak.txt"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "secret not caught"
rm "$AUTHOR/leak.txt"
MENVCTL_RELEASE_TEST=false refused "Sandbox check failed" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "failing tests not caught"

# A file left behind by tests is scanned too.
printf '#!/bin/bash\nprintf "token=%%s\\n" "ghp_$(printf %%036d 0)" >"%s/generated.log"\n' "$AUTHOR" >"$WORK_DIR/leaky-test"
chmod +x "$WORK_DIR/leaky-test"
MENVCTL_RELEASE_TEST="$WORK_DIR/leaky-test" refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 ||
  fail "secret written by tests not caught"
rm "$AUTHOR/generated.log"

# A token committed and then deleted is still caught, even when on a private remote.
base="$(git -C "$AUTHOR" rev-parse HEAD)"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/leak.txt"
git -C "$AUTHOR" add leak.txt
git -C "$AUTHOR" commit -qm "Add leak" -- leak.txt
git -C "$AUTHOR" rm -q leak.txt
git -C "$AUTHOR" commit -qm "Remove leak" -- leak.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "secret in commit history not caught"
git clone -q --bare "$AUTHOR" "$WORK_DIR/private.git"
git -C "$AUTHOR" remote add private "$WORK_DIR/private.git"
git -C "$AUTHOR" fetch -q private
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 ||
  fail "secret on private remote treated as published"
git -C "$AUTHOR" remote remove private
git -C "$AUTHOR" reset -q --soft "$base"

# Token at top of a 4MB file (must not SIGPIPE).
{ printf 'token=%s\n' "ghp_$(printf '%036d' 0)"; head -c 4000000 /dev/zero | tr '\0' 'x'; } >"$AUTHOR/big.txt"
git -C "$AUTHOR" add big.txt
git -C "$AUTHOR" commit -qm "Add big" -- big.txt
git -C "$AUTHOR" rm -q big.txt
git -C "$AUTHOR" commit -qm "Remove big" -- big.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "secret in large diff not caught"
git -C "$AUTHOR" reset -q --soft "$base"

# Token inside a binary file, in working tree and in history.
printf 'bin\0token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/blob.bin"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "secret in binary file not caught"
git -C "$AUTHOR" add blob.bin
git -C "$AUTHOR" commit -qm "Add blob" -- blob.bin
git -C "$AUTHOR" rm -q blob.bin
git -C "$AUTHOR" commit -qm "Remove blob" -- blob.bin
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "secret in binary history not caught"

# Split fetch/push URLs and multiple push URLs.
git clone -q --bare "$AUTHOR" "$WORK_DIR/private-fetch.git"
git -C "$AUTHOR" remote set-url origin "$WORK_DIR/private-fetch.git"
git -C "$AUTHOR" remote set-url --push origin "$WORK_DIR/origin.git"
git -C "$AUTHOR" fetch -q origin
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 ||
  fail "history on fetch URL treated as published on push URL"
git -C "$AUTHOR" remote set-url --add --push origin "$WORK_DIR/private-fetch.git"
MENVCTL_RELEASE_TEST=true refused "several push URLs" /bin/bash "$AUTHOR/menvctl" release 1.4.0 ||
  fail "release with several push URLs not refused"
git -C "$AUTHOR" remote set-url origin "$WORK_DIR/origin.git"
git -C "$AUTHOR" config --unset-all remote.origin.pushurl
git -C "$AUTHOR" fetch -q --prune origin
git -C "$AUTHOR" reset -q --soft "$base"

# Option-like file name must not break grep.
printf 'x\n' >"$AUTHOR/--invalid-option"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/new-leak.txt"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 ||
  fail "option-like file name hid a secret"
rm -f -- "$AUTHOR/--invalid-option" "$AUTHOR/new-leak.txt"

# textconv masking must not hide secrets in history.
printf '*.txt diff=redact\n' >>"$AUTHOR/.git/info/attributes"
git -C "$AUTHOR" config diff.redact.textconv "sed s/ghp_/MASKED/"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/masked.txt"
git -C "$AUTHOR" add masked.txt
git -C "$AUTHOR" commit -qm "Add masked" -- masked.txt
git -C "$AUTHOR" rm -q masked.txt
git -C "$AUTHOR" commit -qm "Remove masked" -- masked.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "textconv hid a secret in history"
git -C "$AUTHOR" config --unset diff.redact.textconv
git -C "$AUTHOR" reset -q --soft "$base"

# Server rejects branch -> tag must not land.
printf '#!/bin/sh\ncase "$1" in refs/heads/*) exit 1 ;; esac\n' >"$WORK_DIR/origin.git/hooks/update"
chmod +x "$WORK_DIR/origin.git/hooks/update"
printf 'y\n' | MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.4.0 >/dev/null 2>&1 && fail "release succeeded against rejecting server"
[[ -z "$(remote_tag v1.4.0)" ]] || fail "tag pushed when branch rejected"
git -C "$AUTHOR" rev-parse -q --verify refs/tags/v1.4.0 >/dev/null && fail "local tag kept after failed push"
rm "$WORK_DIR/origin.git/hooks/update"

step "release publishes with yes, creates GitHub release, and supports Korean terminal keys"
git -C "$AUTHOR" tag -a private-review -m "private" HEAD
git -C "$AUTHOR" config push.followTags true
printf 'n\n' | MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.4.0 >/dev/null
[[ -z "$(remote_tag v1.4.0)" ]] || fail "declined release published"

git config --global url."$WORK_DIR/origin.git".insteadOf "https://github.com/test-owner/menvctl.git"
git -C "$AUTHOR" remote set-url origin "https://github.com/test-owner/menvctl.git"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.4.0 --yes >"$WORK_DIR/release.log" 2>&1
[[ -n "$(remote_tag v1.4.0)" ]] || fail "release tag not pushed"
[[ -z "$(remote_tag private-review)" ]] || fail "unrelated tag pushed"
grep -qF "ARGS release create v1.4.0 --repo test-owner/menvctl --title v1.4.0" "$HOME/.stub-gh-releases" ||
  fail "GitHub release page not created"
grep -qF 'Skill `my-skill`' "$HOME/.stub-gh-releases" || fail "GitHub release page lacks notes"
[[ "$(git -C "$AUTHOR" ls-remote origin refs/heads/main | cut -f1)" == "$(git -C "$AUTHOR" rev-parse HEAD)" ]] ||
  fail "release commit not pushed"
[[ "$(git -C "$AUTHOR" symbolic-ref -q --short HEAD)" == main ]] || fail "release left main"
[[ "$(git -C "$AUTHOR" rev-parse --abbrev-ref '@{upstream}')" == origin/main &&
  "$(git -C "$AUTHOR" rev-parse origin/main)" == "$(git -C "$AUTHOR" rev-parse HEAD)" ]] ||
  fail "release left branch without up-to-date upstream"
[[ -z "$(git -C "$AUTHOR" status --porcelain)" ]] || fail "release left dirty tree"
commit_message="$(git -C "$AUTHOR" log -1 --format=%B)"
grep -qF 'Skill `my-skill`' <<<"$commit_message" || fail "release commit lacks notes"
[[ "$(jq -r .version "$AUTHOR_STATE")" == v1.4.0 ]] || fail "release not recorded"

# Real terminal prompt test (Korean ㅜ = n, typos ignored).
mkdir -p "$HOME/.agents/skills/key-skill"
printf -- '---\nname: key-skill\ndescription: Key.\n---\n' >"$HOME/.agents/skills/key-skill/SKILL.md"
cat >"$WORK_DIR/keys.exp" <<'EXP'
set timeout 15
spawn /bin/bash [lindex $argv 0] capture
expect {
  -re {Track it\? \[y/n\] $} { }
  timeout { puts "KEYS: no prompt"; exit 2 }
}
sleep 0.3
foreach key [list "ㅎ" "x" "\r" "\033\[A"] { send -- $key; sleep 0.3 }
set timeout 2
expect {
  "No items added." { puts "KEYS: a typo answered the question"; exit 3 }
  timeout { }
}
set timeout 15
send -- "ㅜ"
expect {
  "No items added." { puts "KEYS-OK"; exit 0 }
  timeout { puts "KEYS: Korean n ignored"; exit 4 }
}
EXP
/usr/bin/expect -f "$WORK_DIR/keys.exp" "$AUTHOR/menvctl" >"$WORK_DIR/keys.log" 2>&1 || true
grep -q "KEYS-OK" "$WORK_DIR/keys.log" ||
  fail "terminal prompt: $(grep -o 'KEYS: [^[:cntrl:]]*' "$WORK_DIR/keys.log" || tail -3 "$WORK_DIR/keys.log")"
rm -rf "$HOME/.agents/skills/key-skill"

# Default next minor version (v1.4.0 -> v1.5.0).
printf '\n- Keep commits clean.\n' >>"$AUTHOR/rules/AGENTS.md"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release --yes >"$WORK_DIR/release-next.log" 2>&1
grep -qF "No version given, so this is v1.5.0: the next minor version after v1.4.0" "$WORK_DIR/release-next.log" ||
  fail "next minor version not announced"
[[ -n "$(remote_tag v1.5.0)" ]] || fail "v1.5.0 not published"

printf 'PASS\n'
