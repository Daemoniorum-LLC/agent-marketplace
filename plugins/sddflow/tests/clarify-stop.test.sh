#!/usr/bin/env bash
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
hook="${UNDER_TEST:-$here/../hooks/clarify-stop.sh}"
parent="$(cd -- "${TMPDIR:-/tmp}" && pwd -P)" || exit 1
scratch="$(mktemp -d "$parent/clarify.XXXXXXXXXX")" && [ -d "$scratch" ] || { echo "not ok - could not make a temporary directory"; exit 1; }
[[ $scratch == "$parent"/clarify.?????????? && ${scratch##*/} =~ ^clarify\.[0-9a-zA-Z]{10}$ ]] || exit 1
[[ -O $scratch && ! -L $scratch && ! $scratch -ef . ]] || exit 1
trap 'rm -rf -- "$scratch"' EXIT
repo="$scratch/r.test"
mkdir "$repo" || exit 1
printf '# Draft\n**Status:** Draft\n## Decisions\nQ1. Which order? Recommend alphabetical.\n' >"$scratch/draft.md"
cd "$repo"
git init -q -b main
git -c user.name=Example -c user.email=test@example.invalid commit --allow-empty -qm base
git checkout -qb feat/issue-7-example
mkdir -p docs/specs
cp "$scratch/draft.md" docs/specs/issue-7-example.md || exit 1
git add docs
for event in Stop PreToolUse; do
    for mode in strict autonomous learn off; do
        data="$(jq -nc --arg cwd "$repo" --arg e "$event" '{cwd:$cwd,hook_event_name:$e,tool_name:"AskUserQuestion"}')"
        result="$(SDDFLOW_MODE="$mode" bash "$hook" <<<"$data")"
        if [[ $mode == off ]]; then [[ -z $result ]]
        else jq -e '(.systemMessage|startswith("Decision pending.")) and (has("decision")|not)' <<<"$result" >/dev/null; fi
    done
done
git diff --exit-code
echo 'ok 1 - the question remains possible and Stop never loops'
