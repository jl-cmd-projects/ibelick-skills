#!/usr/bin/env bash
set -euo pipefail

upstream_commit=$(git rev-parse --verify "${1:?missing upstream commit}^{commit}")
fork_commit=$(git rev-parse --verify "${2:?missing fork commit}^{commit}")
marker=.github/upstream-commit
plugin_root=plugins/ibelick-skills

read -ra approved_skills <<< "${APPROVED_SKILLS:-extract-taste create-canvas device-frames baseline-ui}"
if [ "${#approved_skills[@]}" -eq 0 ]; then
  echo "APPROVED_SKILLS names no skill" >&2
  exit 1
fi

read -ra owned_paths <<< "${FORK_OWNED_PATHS:-.gitattributes .github .claude-plugin .agents plugins/ibelick-skills/.claude-plugin plugins/ibelick-skills/.codex-plugin plugins/ibelick-skills/assets README.md tests}"
if [ "${#owned_paths[@]}" -eq 0 ]; then
  echo "FORK_OWNED_PATHS names no path" >&2
  exit 1
fi

export GIT_LITERAL_PATHSPECS=1

index_directory=$(mktemp -d)
trap '[ ! -e "$index_directory/index" ] || rm -f "$index_directory/index"; rmdir "$index_directory"' EXIT
export GIT_INDEX_FILE="$index_directory/index"

git read-tree --empty

git ls-tree -r -z "$fork_commit" -- "${owned_paths[@]}" | git update-index -z --index-info

if ! git cat-file -e "${upstream_commit}:LICENSE" 2>/dev/null; then
  echo "upstream commit ${upstream_commit} is missing LICENSE" >&2
  exit 1
fi
license_entry=$(git ls-tree "$upstream_commit" -- LICENSE)
license_mode=${license_entry%% *}
license_rest=${license_entry#* blob }
license_hash=${license_rest%%$'\t'*}
git update-index --add --cacheinfo "${license_mode},${license_hash},LICENSE"
git update-index --add --cacheinfo "${license_mode},${license_hash},${plugin_root}/LICENSE"

for skill in "${approved_skills[@]}"; do
  if ! git cat-file -e "${upstream_commit}:skills/${skill}/SKILL.md" 2>/dev/null; then
    echo "upstream commit ${upstream_commit} is missing skills/${skill}/SKILL.md" >&2
    exit 1
  fi
  git ls-tree -r -z "$upstream_commit" -- "skills/${skill}" | while IFS= read -r -d '' entry; do
    meta=${entry%%$'\t'*}
    path=${entry#*$'\t'}
    printf '%s\t%s/%s\0' "$meta" "$plugin_root" "$path"
  done | git update-index -z --index-info
done

marker_blob=$(printf '%s\n' "$upstream_commit" | git hash-object -w --stdin)
git update-index --add --cacheinfo "100644,${marker_blob},${marker}"

git write-tree
