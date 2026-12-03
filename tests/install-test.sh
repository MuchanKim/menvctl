#!/bin/bash
# End-to-end check of install, update notice, and update with macOS's bash 3.2.
# Releases v1.0.0 and v1.1.0 from a copy of this repo into a throwaway origin,
# with a temporary HOME and a stubbed claude CLI.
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
mkdir -p "$HOME/.claude" "$WORK_DIR/bin"

cat >"$WORK_DIR/bin/claude" <<'EOF'
#!/bin/bash
# Stub: keeps installed plugins and marketplaces as line lists. Ids containing
# "broken" fail to install; ~/.stub-list-fails makes the plugin list fail.
set -e
plugins="$HOME/.stub-plugins" markets="$HOME/.stub-markets"
touch "$plugins" "$markets"
drop() { grep -vxF "$2" "$1" >"$1.tmp" || true; mv "$1.tmp" "$1"; }
case "$1 $2 $3" in
  "plugin list --json") [[ ! -f "$HOME/.stub-list-fails" ]] || { echo "network error" >&2; exit 1; }
    jq -R '{id: .}' "$plugins" | jq -s . ;;
  "plugin marketplace list") jq -R '{name: .}' "$markets" | jq -s . ;;
  "plugin marketplace add") printf '%s\n' "${4#*/}" >>"$markets" ;;
  "plugin marketplace remove") drop "$markets" "$4" ;;
  "plugin install "*) [[ "${@: -1}" != *broken* ]] || { echo "install failed: ${@: -1}" >&2; exit 1; }
    printf '%s\n' "${@: -1}" >>"$plugins" ;;
  "plugin uninstall "*) drop "$plugins" "${@: -1}" ;;
  *) echo "unexpected: $*" >&2; exit 1 ;;
esac
EOF
cat >"$WORK_DIR/bin/gh" <<'EOF'
#!/bin/bash
# Stub: logged in; "release create" records its arguments and notes.
case "$1 $2" in
  "auth status") exit 0 ;;
  "release create") { printf 'ARGS %s\n' "$*"; cat; } >>"$HOME/.stub-gh-releases" ;;
  *) echo "unexpected: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$WORK_DIR/bin/claude" "$WORK_DIR/bin/gh"
export PATH="$WORK_DIR/bin:$PATH"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
# step <label>: a progress line, so a run of a minute or two never looks stuck.
STEP=0
STEPS="$(grep -c "^step " "${BASH_SOURCE[0]}")"
step() { STEP=$((STEP + 1)); printf "  [%2d/%d] %s\n" "$STEP" "$STEPS" "$1"; }
state() { jq -r "$1" "$XDG_STATE_HOME/menvctl/state.json"; }

# Release v1.0.0 from a copy of the working tree.
SRC="$WORK_DIR/src"
rsync -a --exclude .git "$REPO_ROOT/" "$SRC/"
# The simulated versions below must not collide with real release sections.
awk '/^## \[[0-9]/ { exit } { print }' "$SRC/CHANGELOG.md" >"$SRC/c.tmp" && mv "$SRC/c.tmp" "$SRC/CHANGELOG.md"
# Test-only shared keys for the v1.1.0 removal cases: one left untouched locally,
# one whose parent changes type locally.
jq '. + {"env": {"MENVCTL_TEST_ENV": "shared"}, "menvctlDropped": "shared", "menvctlNested": {"a": 1}}' "$SRC/claude/settings.shared.json" \
  >"$SRC/s.tmp" && mv "$SRC/s.tmp" "$SRC/claude/settings.shared.json"
git -C "$SRC" init -q
git -C "$SRC" add -A
git -C "$SRC" commit -qm v1.0.0
git -C "$SRC" tag v1.0.0
git clone -q --bare "$SRC" "$WORK_DIR/origin.git"
git -C "$SRC" remote add origin "$WORK_DIR/origin.git"

REPO="$HOME/menvctl"
git clone -q "$WORK_DIR/origin.git" "$REPO"
INSTALL="$REPO/menvctl"
SETTINGS="$HOME/.claude/settings.json"

# Local settings and an existing skill directory that must survive.
printf '{"theme":"light","permissions":{"deny":["Bash(rm -rf /)"]}}\n' >"$SETTINGS"
mkdir -p "$HOME/.claude/skills/swiftui-pro"
# Stale links an older release made for Codex: removed. Entries not ours: kept.
mkdir -p "$HOME/.agents/skills" "$HOME/.codex" "$WORK_DIR/elsewhere"
ln -s "$REPO/skills/result-brief" "$HOME/.agents/skills/result-brief"
ln -s "$WORK_DIR/elsewhere" "$HOME/.agents/skills/not-ours"
ln -s "$REPO/codex/AGENTS.md" "$HOME/.codex/AGENTS.md"
mkdir -p "$HOME/.agents/skills/own-dir"

# --- v1.0.0 install ---
step "Simulated v1.0.0: first install"
/bin/bash "$INSTALL" --yes >"$WORK_DIR/install.log"

check_agent_skills() {
  local agent="$1" dir="$2" skill_dir skill_name
  for skill_dir in "$REPO"/skills/*/; do
    skill_name="$(basename "$skill_dir")"
    if jq -e --arg a "$agent" --arg skill "$skill_name" '.[$a].skills | index($skill) != null' "$REPO/packages.json" >/dev/null; then
      [[ "$(readlink "$dir/$skill_name")" == "$REPO/skills/$skill_name" && -d "$dir/$skill_name" ]] ||
        fail "$agent skill not linked to the repo: $dir/$skill_name"
    else
      [[ ! -e "$dir/$skill_name" && ! -L "$dir/$skill_name" ]] ||
        fail "unlisted $agent skill installed: $dir/$skill_name"
    fi
  done
}
check_agent_skills claude "$HOME/.claude/skills"
check_agent_skills antigravity "$HOME/.agents/skills"
[[ "$(readlink "$HOME/.claude/CLAUDE.md")" == "$REPO/claude/CLAUDE.md" ]] || fail "CLAUDE.md"
ls -d "$HOME"/.menvctl-backup/*/.claude/skills/swiftui-pro >/dev/null || fail "existing skill not backed up"
ls -d "$HOME"/.claude/skills/*backup* >/dev/null 2>&1 && fail "backup left inside skills dir"
[[ -L "$HOME/.agents/skills/result-brief" || -L "$HOME/.codex/AGENTS.md" ]] && fail "stale repo links left"
[[ -L "$HOME/.agents/skills/not-ours" && -d "$HOME/.agents/skills/own-dir" ]] || fail "an entry menvctl did not make was removed"
grep -qxF "ponytail@ponytail" "$HOME/.stub-plugins" || fail "ponytail not installed"
grep -qxF "ponytail" "$HOME/.stub-markets" || fail "ponytail marketplace not added"
[[ "$(jq -r .theme "$SETTINGS")" == light ]] || fail "local key dropped"
jq -e '.permissions.deny | index("Bash(rm -rf /)")' "$SETTINGS" >/dev/null || fail "local deny dropped"
jq -e '.permissions.deny | index("Bash(git push origin main)")' "$SETTINGS" >/dev/null || fail "shared deny missing"
jq -e '.env.MENVCTL_TEST_ENV' "$SETTINGS" >/dev/null || fail "shared env missing"
grep -qF "menvctl\" check" "$HOME/.zshrc" || fail "update notice not added"
[[ "$(state .version)" == v1.0.0 ]] || fail "state version"
[[ "$(readlink "$HOME/.local/bin/menvctl")" == "$INSTALL" ]] || fail "menvctl not linked into ~/.local/bin"
# Later commands run through the PATH link, as a user would.
MENVCTL="$HOME/.local/bin/menvctl"

# Files ponytail creates at runtime, and the download claude plugin uninstall keeps.
mkdir -p "$HOME/.claude/ponytail-modes" "$HOME/.claude/plugins/cache/ponytail/ponytail/5.3.2"
touch "$HOME/.claude/ponytail-statusline.sh"

step "Second run changes nothing"
# A second run changes nothing: settings, links, plugins, and marketplaces stay identical.
snapshot() {
  cat "$SETTINGS" "$HOME/.stub-plugins" "$HOME/.stub-markets" "$HOME/.zshrc"
  for link in "$HOME"/.claude/skills/* "$HOME"/.agents/skills/* "$HOME/.claude/CLAUDE.md"; do
    [[ -L "$link" ]] && printf '%s -> %s\n' "$link" "$(readlink "$link")"
  done
}
before="$(snapshot)"
# Entries an older release with Codex support left in the state: dropped; missing
# choices.antigravity defaults to enabled on upgrade.
jq 'del(.choices.antigravity) | .choices.codex = 1 | .plugins.codex = [{"id": "github@openai-curated-remote", "cleanup": []}]' \
  "$XDG_STATE_HOME/menvctl/state.json" >"$WORK_DIR/legacy-state.json" &&
  mv "$WORK_DIR/legacy-state.json" "$XDG_STATE_HOME/menvctl/state.json"
/bin/bash "$MENVCTL" --yes >"$WORK_DIR/again.log"
[[ "$(state '.choices | has("codex")')" == false && "$(state '.plugins | has("codex")')" == false ]] ||
  fail "Codex entries kept in the state"
[[ "$(state .choices.antigravity)" == 1 ]] || fail "antigravity did not default on during upgrade"
[[ "$(snapshot)" == "$before" ]] || fail "second run changed state"
grep -qE '^  [+-] ' "$WORK_DIR/again.log" && fail "second run planned changes"

# ~/.agents/skills that is ~/.claude/skills under another name: its links are
# Claude's and stay. An AGENTS.md menvctl did not link stays too.
claude_before="$(for link in "$HOME"/.claude/skills/* "$HOME/.claude/CLAUDE.md"; do printf '%s -> %s\n' "$link" "$(readlink "$link")"; done)"
mv "$HOME/.agents/skills" "$HOME/.agents/skills.real"
ln -s "$HOME/.claude/skills" "$HOME/.agents/skills"
printf 'mine\n' >"$HOME/.codex/AGENTS.md"
/bin/bash "$MENVCTL" --yes >/dev/null
claude_after="$(for link in "$HOME"/.claude/skills/* "$HOME/.claude/CLAUDE.md"; do printf '%s -> %s\n' "$link" "$(readlink "$link")"; done)"
[[ "$claude_after" == "$claude_before" ]] || fail "antigravity sync touched Claude skills through an aliased ~/.agents/skills"
grep -qx mine "$HOME/.codex/AGENTS.md" || fail "an AGENTS.md menvctl did not link was removed"
rm "$HOME/.agents/skills"
mv "$HOME/.agents/skills.real" "$HOME/.agents/skills"

# Local edits made before the update: one dropped key changed, one parent changed type.
jq '.env.MENVCTL_TEST_ENV = "local-model" | .menvctlNested = "mine"' "$SETTINGS" >"$SETTINGS.tmp" &&
  mv "$SETTINGS.tmp" "$SETTINGS"

# --- v1.1.0 ---
step "Simulated v1.1.0: plugins, skills, and settings change"
# ponytail -> superpowers, add a plugin that fails to install, delete liquid-glass,
# drop swift-testing-pro from packages.json only, add a skill packages.json does
# not list, and drop settings keys.
jq '.claude.plugins = [.claude.plugins[] | select(.id != "ponytail@ponytail")]
      + [{"id": "superpowers@claude-plugins-official", "repo": "anthropics/claude-plugins-official", "cleanup": []},
         {"id": "broken@claude-plugins-official", "cleanup": []}]
  | .claude.skills -= ["liquid-glass", "swift-testing-pro"]
  | .antigravity.skills -= ["liquid-glass", "swift-testing-pro"]' \
  "$SRC/packages.json" >"$SRC/packages.json.tmp" && mv "$SRC/packages.json.tmp" "$SRC/packages.json"
jq 'del(.env, .menvctlDropped, .menvctlNested)' "$SRC/claude/settings.shared.json" >"$SRC/s.tmp" && mv "$SRC/s.tmp" "$SRC/claude/settings.shared.json"
rm -rf "$SRC/skills/liquid-glass"
mkdir -p "$SRC/skills/zz-unlisted"
printf -- '---\nname: zz-unlisted\n---\n' >"$SRC/skills/zz-unlisted/SKILL.md"
awk '{ print } /^## \[Unreleased\]/ { print "\n## [1.1.0] - 2026-11-01\n\n- Replaced ponytail with superpowers." }' \
  "$SRC/CHANGELOG.md" >"$SRC/c.tmp" && mv "$SRC/c.tmp" "$SRC/CHANGELOG.md"
git -C "$SRC" add -A
git -C "$SRC" commit -qm "Replace ponytail with superpowers"
git -C "$SRC" tag v1.1.0
git -C "$SRC" push -q origin HEAD:main --tags

# wait_for_cache <tag>: the background refresh has written this tag.
wait_for_cache() {
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    [[ "$(cat "$XDG_STATE_HOME/menvctl/latest-release" 2>/dev/null)" == "$1" ]] && return 0
    sleep 0.5
  done
  return 1
}

step "Update notice for the simulated v1.1.0"
# The notice refreshes in the background, then shows on a later shell start.
/bin/bash "$MENVCTL" check >/dev/null
wait_for_cache v1.1.0 || fail "release cache not refreshed"
/bin/bash "$MENVCTL" check | grep -qF "v1.1.0 is available" || fail "update notice not shown"

# --- update ---
step "Update to simulated v1.1.0: add, remove, clean up"
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update.log" 2>&1

grep -qF "Replaced ponytail with superpowers." "$WORK_DIR/update.log" || fail "release notes not shown"
grep -qF "## [1.0.0]" "$WORK_DIR/update.log" && fail "installed release notes repeated"

grep -qxF "superpowers@claude-plugins-official" "$HOME/.stub-plugins" || fail "superpowers not installed"
grep -qxF "ponytail@ponytail" "$HOME/.stub-plugins" && fail "ponytail not uninstalled"
grep -qxF "ponytail" "$HOME/.stub-markets" && fail "ponytail marketplace left behind"
grep -qxF "claude-plugins-official" "$HOME/.stub-markets" || fail "official marketplace removed"
[[ -e "$HOME/.claude/ponytail-modes" || -e "$HOME/.claude/ponytail-statusline.sh" ]] && fail "ponytail files left behind"
[[ -e "$HOME/.claude/plugins/cache/ponytail" ]] && fail "ponytail plugin cache left behind"
ls "$HOME"/.menvctl-backup/*/.claude/ponytail-statusline.sh >/dev/null || fail "ponytail files not backed up"
[[ -L "$HOME/.claude/skills/liquid-glass" || -L "$HOME/.agents/skills/liquid-glass" ]] && fail "dropped skill left"
[[ -L "$HOME/.claude/skills/swift-testing-pro" || -L "$HOME/.agents/skills/swift-testing-pro" ]] && fail "skill dropped from packages.json only left linked"
grep -qF "skills/swift-testing-pro is not listed in packages.json" "$WORK_DIR/update.log" || fail "skill dropped from packages.json not warned"
jq -e 'has("menvctlDropped")' "$SETTINGS" >/dev/null && fail "dropped settings key left"
[[ "$(jq -r .env.MENVCTL_TEST_ENV "$SETTINGS")" == local-model ]] || fail "locally edited dropped key removed"
[[ "$(jq -r .menvctlNested "$SETTINGS")" == mine ]] || fail "locally retyped dropped key removed"
[[ "$(jq -r .theme "$SETTINGS")" == light ]] || fail "local key dropped on update"
jq -e '.permissions.deny | index("Bash(rm -rf /)")' "$SETTINGS" >/dev/null || fail "local deny dropped on update"
[[ "$(state .version)" == v1.1.0 ]] || fail "state version after update"
[[ "$(state '[.plugins.claude[].id] | index("ponytail@ponytail")')" == null ]] || fail "ponytail still in state"

[[ "$(readlink "$HOME/.claude/skills/swiftui-pro")" == "$REPO/skills/swiftui-pro" ]] || fail "kept skill unlinked"
[[ -L "$HOME/.claude/skills/zz-unlisted" ]] && fail "unlisted skill linked"
grep -qF "skills/zz-unlisted is not listed in packages.json" "$WORK_DIR/update.log" || fail "unlisted skill not warned"

# A failed install is reported, not fatal, and not recorded.
grep -qF "Failed to install Claude plugin broken@claude-plugins-official" "$WORK_DIR/update.log" || fail "failed install not reported"
[[ "$(state '[.plugins.claude[].id] | index("broken@claude-plugins-official")')" == null ]] || fail "failed plugin recorded"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown after update"
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "second update not a no-op"

step "Local-only and prerelease tags are ignored"
# A tag that exists only in the local clone is not offered.
git -C "$REPO" tag v9.0.0
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "update took a local-only tag"
git -C "$REPO" tag -d v9.0.0 >/dev/null

# A prerelease tag is neither announced nor installed.
git -C "$SRC" tag v1.2.0-rc.1
git -C "$SRC" push -q origin --tags
rm -f "$XDG_STATE_HOME/menvctl/latest-release"
/bin/bash "$MENVCTL" check >/dev/null
wait_for_cache v1.1.0 || fail "prerelease treated as latest"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown for a prerelease"
/bin/bash "$MENVCTL" update --yes | grep -qF "Already up to date" || fail "update took a prerelease"

step "Tampered state cannot touch other files"
# A tampered state entry cannot delete or move files outside the plugin cache and agent dirs.
mkdir -p "$HOME/Documents"
touch "$HOME/Documents/keep"
STATE_FILE="$XDG_STATE_HOME/menvctl/state.json"
jq '.plugins.claude += [{"id": "Documents@../..", "cleanup": ["~/Documents"]},
                 {"id": "evil@claude-plugins-official", "cleanup": ["~/Documents", "~/.claude/../Documents"]}]' \
  "$STATE_FILE" >"$STATE_FILE.tmp" && mv "$STATE_FILE.tmp" "$STATE_FILE"
/bin/bash "$MENVCTL" --yes >"$WORK_DIR/tamper.log" 2>&1
[[ -f "$HOME/Documents/keep" ]] || fail "tampered state moved or deleted files"
grep -qF "Skipped invalid plugin id: Documents@../.." "$WORK_DIR/tamper.log" || fail "invalid plugin id not rejected"
grep -qF "Skipped cleanup path outside" "$WORK_DIR/tamper.log" || fail "outside cleanup path not rejected"
grep -qF 'Skipped cleanup path with ".."' "$WORK_DIR/tamper.log" || fail "traversing cleanup path not rejected"

# --- reconfigure: first skill excluded, update notice off ---
step "Reconfigure: a skill excluded, notice off"
first_skill="$(basename "$(ls -d "$REPO"/skills/*/ | sed -n 1p)")"
second_skill="$(basename "$(ls -d "$REPO"/skills/*/ | sed -n 2p)")"
printf 'y\ny\ny\ny\nn\n1\n\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/reconfigure.log"
grep -qF 'menvctl" check' "$HOME/.zshrc" && fail "update notice left in .zshrc after turning it off"
ls "$HOME"/.menvctl-backup/*/.zshrc >/dev/null || fail ".zshrc not backed up before editing"
[[ -L "$HOME/.claude/skills/$first_skill" || -L "$HOME/.agents/skills/$first_skill" ]] && fail "excluded skill still linked"
[[ "$(state '.choices.excluded_skills[0]')" == "$first_skill" ]] || fail "exclusion not saved"
/bin/bash "$MENVCTL" --yes >/dev/null
[[ -L "$HOME/.claude/skills/$first_skill" || -L "$HOME/.agents/skills/$first_skill" ]] && fail "exclusion not kept on later runs"

step "Reconfigure: Claude Code and Antigravity off, then on again"
printf 'n\ny\ny\ny\nn\n\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/claude-off.log" 2>&1
[[ -z "$(find "$HOME/.claude/skills" -type l)" ]] || fail "skills kept with Claude Code off"
[[ "$(readlink "$HOME/.agents/skills/swiftui-pro")" == "$REPO/skills/swiftui-pro" ]] || fail "Antigravity skills dropped when only Claude Code was off"
grep -qxF "superpowers@claude-plugins-official" "$HOME/.stub-plugins" && fail "plugins kept with Claude Code off"
[[ "$(state .choices.claude)" == 0 && "$(state '.plugins.claude | length')" == 0 ]] || fail "Claude Code off not recorded"
/bin/bash "$MENVCTL" </dev/null >"$WORK_DIR/claude-off-again.log" 2>&1
grep -qF "Using saved choices" "$WORK_DIR/claude-off-again.log" || fail "Claude Code off asked again"
[[ -z "$(find "$HOME/.claude/skills" -type l)" ]] || fail "Claude Code off not kept on later runs"
printf 'y\ny\ny\nn\nn\n\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/antigravity-off.log" 2>&1
[[ "$(state .choices.claude)" == 1 && "$(state .choices.antigravity)" == 0 ]] || fail "Antigravity off not recorded"
[[ -L "$HOME/.agents/skills/swiftui-pro" ]] && fail "Antigravity skills kept when off"
[[ -L "$HOME/.agents/skills/not-ours" && -d "$HOME/.agents/skills/own-dir" ]] || fail "Antigravity off touched non-repo entries"
[[ -L "$HOME/.claude/skills/$first_skill" ]] && fail "exclusion lost while Claude Code was off"
grep -qxF "superpowers@claude-plugins-official" "$HOME/.stub-plugins" || fail "plugins not reinstalled"
printf 'y\ny\ny\ny\nn\n\ny\n' | /bin/bash "$MENVCTL" --reconfigure >"$WORK_DIR/antigravity-on.log" 2>&1
[[ "$(state .choices.antigravity)" == 1 ]] || fail "Antigravity on not recorded"
[[ "$(readlink "$HOME/.agents/skills/swiftui-pro")" == "$REPO/skills/swiftui-pro" ]] || fail "Antigravity skills not relinked"

# --- v1.2.0: every skill removed ---
step "Simulated v1.2.0: every skill removed; declined update rolls back"
rm -rf "$SRC/skills"
git -C "$SRC" add -A
git -C "$SRC" commit -qm "Remove all skills"
git -C "$SRC" tag v1.2.0
git -C "$SRC" push -q origin HEAD:main --tags
installed_head="$(git -C "$REPO" rev-parse HEAD)"

# With the notice turned off, check stays silent even when a newer release is cached.
printf 'v1.2.0\n' >"$XDG_STATE_HOME/menvctl/latest-release"
[[ -z "$(/bin/bash "$MENVCTL" check)" ]] || fail "notice shown while turned off"

# A declined update puts the previous checkout back, so linked files match the installed version.
printf 'n\n' | /bin/bash "$MENVCTL" update >"$WORK_DIR/declined.log"
[[ "$(git -C "$REPO" rev-parse HEAD)" == "$installed_head" ]] || fail "declined update kept the new checkout"
[[ "$(state .version)" == v1.1.0 ]] || fail "declined update changed the recorded version"

# A local branch named like the release does not shadow the tag.
git -C "$REPO" branch v1.2.0 "$installed_head"
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update-1.2.log"
[[ "$(git -C "$REPO" rev-parse HEAD)" == "$(git -C "$SRC" rev-parse 'v1.2.0^{commit}')" ]] ||
  fail "update checked out a branch instead of the release tag"
[[ "$(state .version)" == v1.2.0 ]] || fail "state version after v1.2.0"
[[ -z "$(find "$HOME/.claude/skills" -type l)" ]] || fail "skill links left after every skill was removed"

# --- v1.3.0 tagged while this clone is on main: update applies in place ---
step "Simulated v1.3.0: update in place on main"
git -C "$REPO" checkout -q main
git -C "$REPO" pull -q --ff-only origin main
git -C "$SRC" commit -q --allow-empty -m "Release v1.3.0"
git -C "$SRC" tag v1.3.0
git -C "$SRC" push -q origin HEAD:main --tags
git -C "$REPO" pull -q --ff-only origin main
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update-1.3.log"
[[ "$(git -C "$REPO" symbolic-ref -q --short HEAD)" == main ]] || fail "update left the branch it was already on"
[[ "$(state .version)" == v1.3.0 ]] || fail "state version after in-place update"

# --- v1.4.0 adds a plugin while the plugin list fails ---
step "Simulated v1.4.0: plugin list fails, then recovers"
jq '.claude.plugins += [{"id": "late@claude-plugins-official", "cleanup": []}]' "$SRC/packages.json" \
  >"$SRC/packages.json.tmp" && mv "$SRC/packages.json.tmp" "$SRC/packages.json"
git -C "$SRC" commit -qam "Add a plugin"
git -C "$SRC" tag v1.4.0
git -C "$SRC" push -q origin HEAD:main --tags
# A failed plugin list skips plugin changes and keeps the record, so later removals still work.
recorded_before="$(state '.plugins.claude')"
touch "$HOME/.stub-list-fails"
/bin/bash "$MENVCTL" update --yes >"$WORK_DIR/update-1.4.log" 2>&1
grep -qF "## [1." "$WORK_DIR/update-1.4.log" && fail "release notes older than the installed version shown"
grep -qF "Could not list Claude plugins" "$WORK_DIR/update-1.4.log" || fail "failed plugin list not reported"
[[ "$(state '.plugins.claude')" == "$recorded_before" ]] || fail "failed plugin list erased the plugin record"
[[ "$(state .version)" == v1.4.0 ]] || fail "failed plugin list blocked the rest of the update"
rm "$HOME/.stub-list-fails"
/bin/bash "$MENVCTL" --yes >/dev/null 2>&1
grep -qxF "late@claude-plugins-official" "$HOME/.stub-plugins" || fail "plugin not installed once the list works"

# --- capture and release, on a separate authoring machine ---
step "capture: hand-installed skills and plugins"
export HOME="$WORK_DIR/author-home"
export XDG_STATE_HOME="$HOME/.local/state"
mkdir -p "$HOME/.claude"
AUTHOR="$HOME/menvctl"
AUTHOR_STATE="$XDG_STATE_HOME/menvctl/state.json"
git clone -q "$WORK_DIR/origin.git" "$AUTHOR"
/bin/bash "$AUTHOR/menvctl" --yes >/dev/null 2>&1

# Installed by hand: a Claude skill, an Antigravity skill, a skill a tool owns, and a Claude plugin.
mkdir -p "$HOME/.claude/skills/my-skill" "$HOME/.claude/skills/tool-skill" "$HOME/.agents/skills/agy-skill"
printf -- '---\nname: my-skill\n---\n' >"$HOME/.claude/skills/my-skill/SKILL.md"
printf -- '---\nname: tool-skill\n---\n' >"$HOME/.claude/skills/tool-skill/SKILL.md"
printf -- '---\nname: agy-skill\n---\n' >"$HOME/.agents/skills/agy-skill/SKILL.md"
mkdir "$HOME/.claude/skills/tool-skill/.git"
# A skill linked from a project elsewhere: the link goes, the project stays.
mkdir -p "$WORK_DIR/projects/ext-skill"
printf -- '---\nname: ext-skill\n---\n' >"$WORK_DIR/projects/ext-skill/SKILL.md"
ln -s "$WORK_DIR/projects/ext-skill" "$HOME/.claude/skills/ext-skill"
claude plugin install handmade@claude-plugins-official
/bin/bash "$AUTHOR/menvctl" capture --yes >"$WORK_DIR/capture.log" 2>&1
jq -e '.claude.skills | index("my-skill")' "$AUTHOR/packages.json" >/dev/null || fail "hand-made skill not captured"
jq -e '.antigravity.skills | index("agy-skill")' "$AUTHOR/packages.json" >/dev/null || fail "hand-made Antigravity skill not captured"
jq -e '.claude.plugins | any(.id == "handmade@claude-plugins-official")' "$AUTHOR/packages.json" >/dev/null ||
  fail "hand-installed plugin not captured"
jq -e '.claude.skills | index("tool-skill")' "$AUTHOR/packages.json" >/dev/null && fail "tool-owned skill captured"
[[ -f "$AUTHOR/skills/my-skill/SKILL.md" && -f "$AUTHOR/skills/agy-skill/SKILL.md" ]] || fail "captured skill not copied into the repo"
[[ "$(readlink "$HOME/.claude/skills/my-skill")" == "$AUTHOR/skills/my-skill" ]] || fail "captured skill not linked from the repo"
[[ "$(readlink "$HOME/.agents/skills/agy-skill")" == "$AUTHOR/skills/agy-skill" ]] || fail "captured Antigravity skill not linked from the repo"
ls -d "$HOME"/.menvctl-backup/*/.claude/skills/my-skill >/dev/null || fail "captured skill original not backed up"
ls -d "$HOME"/.menvctl-backup/*/.agents/skills/agy-skill >/dev/null || fail "captured Antigravity skill original not backed up"
ls -d "$HOME"/.menvctl-backup/*/.claude/skills/ext-skill >/dev/null || fail "captured link not backed up"
[[ -f "$WORK_DIR/projects/ext-skill/SKILL.md" ]] || fail "capture touched a project outside ~/.claude"
[[ "$(readlink "$HOME/.claude/skills/ext-skill")" == "$AUTHOR/skills/ext-skill" ]] || fail "captured linked skill not linked from the repo"

# n leaves the item untouched, and capture offers it again next time.
mkdir -p "$HOME/.claude/skills/other-skill"
printf -- '---\nname: other-skill\n---\n' >"$HOME/.claude/skills/other-skill/SKILL.md"
# Output is captured first: grep -q stopping early would SIGPIPE capture under pipefail.
output="$(printf 'n\n' | /bin/bash "$AUTHOR/menvctl" capture)"
grep -qF "No items added" <<<"$output" || fail "n did not skip"
jq -e '.claude.skills | index("other-skill")' "$AUTHOR/packages.json" >/dev/null && fail "skipped skill added"
[[ -f "$HOME/.claude/skills/other-skill/SKILL.md" ]] || fail "skipped skill moved"
output="$(printf 'n\n' | /bin/bash "$AUTHOR/menvctl" capture)"
grep -qF "Claude skill other-skill" <<<"$output" || fail "skipped skill not offered again"
rm -rf "$HOME/.claude/skills/other-skill"

# A different skill already in skills/ under the same name: refused and left in place.
mkdir -p "$AUTHOR/skills/dup-skill" "$HOME/.claude/skills/dup-skill"
printf -- '---\nname: dup-skill\n---\nRepo version\n' >"$AUTHOR/skills/dup-skill/SKILL.md"
printf -- '---\nname: dup-skill\n---\nLocal version\n' >"$HOME/.claude/skills/dup-skill/SKILL.md"
/bin/bash "$AUTHOR/menvctl" capture --yes >"$WORK_DIR/capture-dup.log" 2>&1
grep -qF "skills/dup-skill already holds a different skill" "$WORK_DIR/capture-dup.log" || fail "same-name skill conflict not reported"
jq -e '.claude.skills | index("dup-skill")' "$AUTHOR/packages.json" >/dev/null && fail "conflicting skill added"
grep -qF "Local version" "$HOME/.claude/skills/dup-skill/SKILL.md" || fail "conflicting skill original moved or changed"
rm -rf "$HOME/.claude/skills/dup-skill" "$AUTHOR/skills/dup-skill"

step "release: refuses old versions, no changes, secrets, failing checks; writes missing notes"
# release refuses: an old version, no CHANGELOG section, a secret, failing tests.
remote_tag() { git -C "$AUTHOR" ls-remote --tags origin "refs/tags/$1"; }
# refused <message> <command...>: the command fails and prints the message (pipefail would
# otherwise report the expected failure instead of the grep).
refused() {
  local message="$1" output
  shift
  if output="$("$@" 2>&1)"; then return 1; fi
  grep -qF "$message" <<<"$output"
}
refused "is not newer than" /bin/bash "$AUTHOR/menvctl" release 1.4.0 || fail "released a version that is not newer"

# Nothing changed since the last release: refused, nothing written.
git clone -q "$WORK_DIR/origin.git" "$WORK_DIR/clean-clone"
refused "Nothing changed since v1.4.0" /bin/bash "$WORK_DIR/clean-clone/menvctl" release 1.4.1 ||
  fail "release with no changes not refused"
[[ -z "$(git -C "$WORK_DIR/clean-clone" status --porcelain)" ]] || fail "refused release changed files"

# No CHANGELOG section: release writes one from the changes since v1.4.0. Besides the
# captured items, drop a plugin and edit a rule file.
jq '.claude.plugins = [.claude.plugins[] | select(.id != "late@claude-plugins-official")]' "$AUTHOR/packages.json" \
  >"$AUTHOR/p.tmp" && mv "$AUTHOR/p.tmp" "$AUTHOR/packages.json"
printf '\n- Review in small steps.\n' >>"$AUTHOR/claude/CLAUDE.md"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 </dev/null >"$WORK_DIR/notes.log" 2>&1
grep -qF "one was written from the changes since v1.4.0" "$WORK_DIR/notes.log" || fail "missing notes not generated"
notes="$(awk '/^## \[1\.5\.0\]/ { found = 1; next } found && /^## \[/ { exit } found' "$AUTHOR/CHANGELOG.md")"
for expected in '### Added' '- Claude skill `my-skill`' '- Claude skill `ext-skill`' \
  '- Antigravity skill `agy-skill`' \
  '- Claude plugin `handmade@claude-plugins-official`' '### Removed' '- Claude plugin `late@claude-plugins-official`' \
  '### Changed' '- `claude/CLAUDE.md`'; do
  grep -qxF -- "$expected" <<<"$notes" || fail "generated notes lack: $expected"
done
grep -qE 'packages\.json|CHANGELOG\.md|skills/my-skill' <<<"$notes" && fail "generated notes list files already itemized"
[[ -z "$(remote_tag v1.5.0)" ]] || fail "generating notes published something"
# A second run uses the section already written instead of adding another.
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 </dev/null >/dev/null 2>&1
[[ "$(grep -c '^## \[1\.5\.0\]' "$AUTHOR/CHANGELOG.md")" == 1 ]] || fail "notes generated twice"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/leak.txt"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "secret not caught"
rm "$AUTHOR/leak.txt"
MENVCTL_RELEASE_TEST=false refused "Sandbox check failed" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "failing tests not caught"

# A file the tests leave behind is scanned too.
printf '#!/bin/bash\nprintf "token=%%s\\n" "ghp_$(printf %%036d 0)" >"%s/generated.log"\n' "$AUTHOR" >"$WORK_DIR/leaky-test"
chmod +x "$WORK_DIR/leaky-test"
MENVCTL_RELEASE_TEST="$WORK_DIR/leaky-test" refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 ||
  fail "secret written by the tests not caught"
rm "$AUTHOR/generated.log"

# A token committed and then deleted is still in the history the push would publish.
base="$(git -C "$AUTHOR" rev-parse HEAD)"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/leak.txt"
git -C "$AUTHOR" add leak.txt
git -C "$AUTHOR" commit -qm "Add leak" -- leak.txt
git -C "$AUTHOR" rm -q leak.txt
git -C "$AUTHOR" commit -qm "Remove leak" -- leak.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "secret in commit history not caught"
# The same history already on a private remote is still unpublished on origin.
git clone -q --bare "$AUTHOR" "$WORK_DIR/private.git"
git -C "$AUTHOR" remote add private "$WORK_DIR/private.git"
git -C "$AUTHOR" fetch -q private
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 ||
  fail "secret on a private remote treated as published"
git -C "$AUTHOR" remote remove private
git -C "$AUTHOR" reset -q --soft "$base"

# A token at the top of a large file: the scan must not stop reading early and miss it.
{ printf 'token=%s\n' "ghp_$(printf '%036d' 0)"; head -c 4000000 /dev/zero | tr '\0' 'x'; } >"$AUTHOR/big.txt"
git -C "$AUTHOR" add big.txt
git -C "$AUTHOR" commit -qm "Add big" -- big.txt
git -C "$AUTHOR" rm -q big.txt
git -C "$AUTHOR" commit -qm "Remove big" -- big.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "secret in a large diff not caught"
git -C "$AUTHOR" reset -q --soft "$base"

# A token inside a binary file, in the working tree and in history.
printf 'bin\0token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/blob.bin"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "secret in a binary file not caught"
git -C "$AUTHOR" add blob.bin
git -C "$AUTHOR" commit -qm "Add blob" -- blob.bin
git -C "$AUTHOR" rm -q blob.bin
git -C "$AUTHOR" commit -qm "Remove blob" -- blob.bin
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "secret in binary history not caught"

# origin fetches from a private repo that has this history but pushes to the public one.
git clone -q --bare "$AUTHOR" "$WORK_DIR/private-fetch.git"
git -C "$AUTHOR" remote set-url origin "$WORK_DIR/private-fetch.git"
git -C "$AUTHOR" remote set-url --push origin "$WORK_DIR/origin.git"
git -C "$AUTHOR" fetch -q origin
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 ||
  fail "history on the fetch URL treated as published on the push URL"
# Several push URLs: release cannot tell which is public, so it refuses.
git -C "$AUTHOR" remote set-url --add --push origin "$WORK_DIR/private-fetch.git"
MENVCTL_RELEASE_TEST=true refused "several push URLs" /bin/bash "$AUTHOR/menvctl" release 1.5.0 ||
  fail "release with several push URLs not refused"
git -C "$AUTHOR" remote set-url origin "$WORK_DIR/origin.git"
git -C "$AUTHOR" config --unset-all remote.origin.pushurl
git -C "$AUTHOR" fetch -q --prune origin
git -C "$AUTHOR" reset -q --soft "$base"

# A file named like a grep option must not end the scan early.
printf 'x\n' >"$AUTHOR/--invalid-option"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/new-leak.txt"
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 ||
  fail "an option-like file name hid a secret"
rm -f -- "$AUTHOR/--invalid-option" "$AUTHOR/new-leak.txt"

# A textconv that masks tokens must not hide them in history.
printf '*.txt diff=redact\n' >>"$AUTHOR/.git/info/attributes"
git -C "$AUTHOR" config diff.redact.textconv "sed s/ghp_/MASKED/"
printf 'token=%s\n' "ghp_$(printf '%036d' 0)" >"$AUTHOR/masked.txt"
git -C "$AUTHOR" add masked.txt
git -C "$AUTHOR" commit -qm "Add masked" -- masked.txt
git -C "$AUTHOR" rm -q masked.txt
git -C "$AUTHOR" commit -qm "Remove masked" -- masked.txt
MENVCTL_RELEASE_TEST=true refused "Possible secrets" /bin/bash "$AUTHOR/menvctl" release 1.5.0 || fail "textconv hid a secret in history"
git -C "$AUTHOR" config --unset diff.redact.textconv
git -C "$AUTHOR" reset -q --soft "$base"

# The server rejects the branch but would accept the tag: nothing may be published.
printf '#!/bin/sh\ncase "$1" in refs/heads/*) exit 1 ;; esac\n' >"$WORK_DIR/origin.git/hooks/update"
chmod +x "$WORK_DIR/origin.git/hooks/update"
printf 'y\n' | MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 >/dev/null 2>&1 && fail "release succeeded against a rejecting server"
[[ -z "$(remote_tag v1.5.0)" ]] || fail "tag published although the branch was rejected"
git -C "$AUTHOR" rev-parse -q --verify refs/tags/v1.5.0 >/dev/null && fail "local tag kept after a failed push"
rm "$WORK_DIR/origin.git/hooks/update"

# Only the release tag is published, not other annotated tags in the history,
# even with push.followTags turned on.
git -C "$AUTHOR" tag -a private-review -m "private note" HEAD
git -C "$AUTHOR" config push.followTags true
[[ -z "$(remote_tag v1.5.0)" ]] || fail "a refused release was published"

step "release publishes only with a yes, only its own refs"
# Declined, and no answer at all, publish nothing.
printf 'n\n' | MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 >/dev/null
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 </dev/null >/dev/null
[[ -z "$(remote_tag v1.5.0)" ]] || fail "release published without a yes"

# Accepted: committed, tagged, pushed, given a GitHub release page, and recorded here
# without leaving main. origin gets a GitHub-style URL that git maps to the local server.
git config --global url."$WORK_DIR/origin.git".insteadOf "https://github.com/test-owner/menvctl.git"
git -C "$AUTHOR" remote set-url origin "https://github.com/test-owner/menvctl.git"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release 1.5.0 --yes >"$WORK_DIR/release.log" 2>&1
[[ -n "$(remote_tag v1.5.0)" ]] || fail "release tag not pushed"
grep -qF "ARGS release create v1.5.0 --repo test-owner/menvctl --title v1.5.0" "$HOME/.stub-gh-releases" ||
  fail "GitHub release page not created"
grep -qF 'Claude plugin `handmade@claude-plugins-official`' "$HOME/.stub-gh-releases" || fail "GitHub release page lacks the notes"
[[ -z "$(remote_tag private-review)" ]] || fail "release published an unrelated tag"
[[ "$(git -C "$AUTHOR" ls-remote origin refs/heads/main | cut -f1)" == "$(git -C "$AUTHOR" rev-parse HEAD)" ]] ||
  fail "release commit not pushed"
[[ "$(git -C "$AUTHOR" symbolic-ref -q --short HEAD)" == main ]] || fail "release left main"
[[ "$(git -C "$AUTHOR" rev-parse --abbrev-ref '@{upstream}')" == origin/main &&
  "$(git -C "$AUTHOR" rev-parse origin/main)" == "$(git -C "$AUTHOR" rev-parse HEAD)" ]] ||
  fail "release left the branch without an up-to-date upstream"
[[ -z "$(git -C "$AUTHOR" status --porcelain)" ]] || fail "release left uncommitted changes"
commit_message="$(git -C "$AUTHOR" log -1 --format=%B)"
grep -qF 'Claude plugin `handmade@claude-plugins-official`' <<<"$commit_message" || fail "release commit lacks its notes"
[[ "$(jq -r .version "$AUTHOR_STATE")" == v1.5.0 ]] || fail "release not recorded on the authoring machine"

step "Prompts in a real terminal: typos are ignored, Korean-layout keys work"
# expect drives a pseudo terminal, where a question takes a single key.
mkdir -p "$HOME/.claude/skills/key-skill"
printf -- '---\nname: key-skill\n---\n' >"$HOME/.claude/skills/key-skill/SKILL.md"
# Quoted heredoc: the Tcl script reaches expect untouched by bash.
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
rm -rf "$HOME/.claude/skills/key-skill"

# No version given: the next minor version after the published v1.5.0.
printf '\n- Keep reviews short.\n' >>"$AUTHOR/claude/CLAUDE.md"
MENVCTL_RELEASE_TEST=true /bin/bash "$AUTHOR/menvctl" release --yes >"$WORK_DIR/release-next.log" 2>&1
grep -qF "No version given, so this is v1.6.0: the next minor version after v1.5.0" "$WORK_DIR/release-next.log" ||
  fail "next minor version not announced"
[[ -n "$(remote_tag v1.6.0)" ]] || fail "release without a version did not publish v1.6.0"
grep -qx '## \[1\.6\.0\] - .*' "$AUTHOR/CHANGELOG.md" || fail "notes for the computed version not written"

printf 'PASS\n'
