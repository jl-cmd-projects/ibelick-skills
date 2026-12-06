#!/usr/bin/env bash
set -euo pipefail

sync_script="$(cd "$(dirname "$0")" && pwd)/sync-ibelick.sh"
repository=$(mktemp -d)
trap 'rm -rf "$repository"' EXIT
cd "$repository"
git init -q
git config user.name test
git config user.email test@example.com

write() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1"
}

commit_files() {
  git rm -rq --cached --ignore-unmatch . > /dev/null
  git ls-files -z --others | xargs -0 -r git add --
  git commit -qm "$1" --allow-empty
  git rev-parse HEAD
}

reset_worktree() {
  git ls-files -z | xargs -0 -r rm -f
}

# Build synthetic upstream commit matching ibelick/skills structure
write LICENSE "MIT License - Julien Thibeaut"
write README.md "upstream readme"
write opencode.json '{"upstream":true}'
write .claude-plugin/marketplace.json '{"name":"ibelick"}'
write skills/extract-taste/SKILL.md "extract-taste v2"
write skills/extract-taste/canvas/canvas.js "console.log('canvas');"
write skills/extract-taste/measure.mjs "export const m = 1;"
write "skills/extract-taste/with space.txt" "spaced file"
write skills/create-canvas/SKILL.md "create-canvas v2"
write skills/device-frames/SKILL.md "device-frames v2"
write skills/baseline-ui/SKILL.md "baseline-ui v2"
write skills/filming-software/SKILL.md "excluded skill 1"
write skills/improve-ui/SKILL.md "excluded skill 2"
write skills/session-reels/SKILL.md "excluded skill 3"
upstream_commit=$(commit_files upstream)

# Build synthetic fork commit with fork-owned files and stale skill content
reset_worktree
write .gitattributes "*.sh text eol=lf"
write .github/workflows/upstream-sync.yml "fork workflow"
write .github/upstream-sync/sync-ibelick.sh "fork sync script"
chmod +x .github/upstream-sync/sync-ibelick.sh
write .claude-plugin/marketplace.json '{"name":"ibelick-skills"}'
write .agents/plugins/marketplace.json '{"name":"ibelick-skills","codex":true}'
write plugins/ibelick-skills/.claude-plugin/plugin.json '{"name":"ibelick-skills"}'
write plugins/ibelick-skills/.codex-plugin/plugin.json '{"name":"ibelick-skills","skills":"./skills/"}'
write plugins/ibelick-skills/assets/ibelick-skills.svg "<svg/>"
write README.md "fork readme"
write tests/test_plugin_layout.py "fork test"
write plugins/ibelick-skills/skills/baseline-ui/SKILL.md "baseline-ui v1"
write plugins/ibelick-skills/skills/baseline-ui/stale.md "stale file"
write plugins/ibelick-skills/skills/filming-software/SKILL.md "must be dropped"
fork_commit=$(commit_files fork)

failures=0
expect() {
  local tree=$1 path=$2 expected=$3 label=$4 found
  found=$(git cat-file -p "$tree:$path" 2>/dev/null || echo "<missing>")
  if [ "$found" != "$expected" ]; then
    echo "FAIL ${label}: ${path} is '${found}', expected '${expected}'"
    failures=$((failures + 1))
  fi
}

tree=$("$sync_script" "$upstream_commit" "$fork_commit")

# Approved skills copied cleanly
expect "$tree" plugins/ibelick-skills/skills/extract-taste/SKILL.md "extract-taste v2" "approved"
expect "$tree" plugins/ibelick-skills/skills/extract-taste/canvas/canvas.js "console.log('canvas');" "nested file"
expect "$tree" plugins/ibelick-skills/skills/extract-taste/measure.mjs "export const m = 1;" "sibling file"
expect "$tree" "plugins/ibelick-skills/skills/extract-taste/with space.txt" "spaced file" "path with space"
expect "$tree" plugins/ibelick-skills/skills/create-canvas/SKILL.md "create-canvas v2" "approved"
expect "$tree" plugins/ibelick-skills/skills/device-frames/SKILL.md "device-frames v2" "approved"
expect "$tree" plugins/ibelick-skills/skills/baseline-ui/SKILL.md "baseline-ui v2" "approved"

# Stale and excluded files absent
expect "$tree" plugins/ibelick-skills/skills/baseline-ui/stale.md "<missing>" "stale dropped"
expect "$tree" plugins/ibelick-skills/skills/filming-software/SKILL.md "<missing>" "excluded skill"
expect "$tree" plugins/ibelick-skills/skills/improve-ui/SKILL.md "<missing>" "excluded skill"
expect "$tree" plugins/ibelick-skills/skills/session-reels/SKILL.md "<missing>" "excluded skill"
expect "$tree" skills/extract-taste/SKILL.md "<missing>" "no root skills dir"
expect "$tree" opencode.json "<missing>" "no upstream root files"

# Upstream LICENSE synced to both root and plugin directory
expect "$tree" LICENSE "MIT License - Julien Thibeaut" "root license"
expect "$tree" plugins/ibelick-skills/LICENSE "MIT License - Julien Thibeaut" "plugin license"

# Fork-owned files preserved
expect "$tree" .github/workflows/upstream-sync.yml "fork workflow" "fork owned"
expect "$tree" .claude-plugin/marketplace.json '{"name":"ibelick-skills"}' "fork marketplace"
expect "$tree" .agents/plugins/marketplace.json '{"name":"ibelick-skills","codex":true}' "codex marketplace"
expect "$tree" plugins/ibelick-skills/.claude-plugin/plugin.json '{"name":"ibelick-skills"}' "claude plugin json"
expect "$tree" plugins/ibelick-skills/.codex-plugin/plugin.json '{"name":"ibelick-skills","skills":"./skills/"}' "codex plugin json"
expect "$tree" plugins/ibelick-skills/assets/ibelick-skills.svg "<svg/>" "assets"
expect "$tree" README.md "fork readme" "fork readme"
expect "$tree" tests/test_plugin_layout.py "fork test" "fork test"
expect "$tree" .github/upstream-commit "$upstream_commit" "upstream marker"

# Executable mode preserved on scripts when supported by filesystem
if [ "$(git ls-tree "$fork_commit" .github/upstream-sync/sync-ibelick.sh | cut -c1-6)" = "100755" ]; then
  if [ "$(git ls-tree "$tree" .github/upstream-sync/sync-ibelick.sh | cut -c1-6)" != "100755" ]; then
    echo "FAIL exec mode: .github/upstream-sync/sync-ibelick.sh lost executable mode"
    failures=$((failures + 1))
  fi
fi

# Missing approved skill upstream must fail
if APPROVED_SKILLS="extract-taste missing-skill" "$sync_script" "$upstream_commit" "$fork_commit" >/dev/null 2>&1; then
  echo "FAIL missing skill: script succeeded despite missing upstream skill"
  failures=$((failures + 1))
fi

# Blank env vars must fail
if APPROVED_SKILLS="   " "$sync_script" "$upstream_commit" "$fork_commit" >/dev/null 2>&1; then
  echo "FAIL blank APPROVED_SKILLS built a tree"
  failures=$((failures + 1))
fi
if FORK_OWNED_PATHS="   " "$sync_script" "$upstream_commit" "$fork_commit" >/dev/null 2>&1; then
  echo "FAIL blank FORK_OWNED_PATHS built a tree"
  failures=$((failures + 1))
fi

# HEAD and index must remain untouched
if [ "$(git rev-parse HEAD)" != "$fork_commit" ] || [ -n "$(git diff --cached --name-only)" ]; then
  echo "FAIL side effect: sync script modified HEAD or the repository index"
  failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
  exit 1
fi
echo "sync-ibelick.sh: all checks passed"
