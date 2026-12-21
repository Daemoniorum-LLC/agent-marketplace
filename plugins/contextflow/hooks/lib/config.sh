#!/usr/bin/env bash
# contextflow settings. Sources, later wins: defaults.json < ~/.claude/contextflow.json < <repo>/.contextflow.json
# < CONTEXTFLOW_* environment. A missing file is ignored. A file that exists but is not a readable JSON object turns
# contextflow off and is named in CF_CONFIG_PROBLEM: it may be the file holding an opt-out, and an opt-out is never
# lost (spec P7).
CF_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# cf_load_config [repo-root]: sets CF_CONFIG (merged JSON) and CF_CONFIG_PROBLEM (empty when all is well).
cf_load_config() {
  local files=("$CF_ROOT/defaults.json") f
  CF_CONFIG_PROBLEM=""
  for f in "$HOME/.claude/contextflow.json" "${1:+$1/.contextflow.json}"; do
    [[ -n "$f" && -e "$f" ]] || continue
    if jq -e 'type == "object"' "$f" >/dev/null 2>&1; then
      files+=("$f")
    else
      CF_CONFIG='{"enabled": false}'
      CF_CONFIG_PROBLEM="$f is not a readable JSON object, so contextflow is off until it is fixed."
      return 0
    fi
  done
  # Any file's "enabled": false wins over the others: a repo file cannot switch the plugin back on against a user's
  # opt-out. Only the environment, set on purpose for one shell, overrides it.
  if ! CF_CONFIG=$(jq -s '. as $all | reduce $all[] as $x ({}; . * $x)
                          | if ($all | any(.enabled == false)) then .enabled = false else . end' \
                     "${files[@]}" 2>/dev/null) || [[ -z "$CF_CONFIG" ]]; then
    CF_CONFIG='{"enabled": false}'
    CF_CONFIG_PROBLEM="the settings could not be merged, so contextflow is off."
    return 0
  fi
  cf_env CONTEXTFLOW_ENABLED enabled '^(true|false)$' json
  cf_env CONTEXTFLOW_SHARE share '^(0?\.[0-9]+|1(\.0+)?)$' json
  cf_env CONTEXTFLOW_MIN_TURNS minTurnsBetweenClears '^[0-9]+$' json
  cf_env CONTEXTFLOW_CEILING_TOKENS ceilingTokens '^[0-9]+$' json
  cf_env CONTEXTFLOW_CLEAR_BY clearBy '^(person|external)$' string
}

# cf_env <VAR> <key> <regex> <json|string>: apply one CONTEXTFLOW_* override when it is well-formed.
cf_env() {
  local v=${!1:-}
  [[ -n "$v" && "$v" =~ $3 ]] || return 0
  if [[ "$4" == json ]]; then
    CF_CONFIG=$(jq --argjson v "$v" ".$2 = \$v" <<<"$CF_CONFIG")
  else
    CF_CONFIG=$(jq --arg v "$v" ".$2 = \$v" <<<"$CF_CONFIG")
  fi
}

# cf_enabled: true unless the merged settings say otherwise.
cf_enabled() { [[ "$(jq -r '.enabled' <<<"$CF_CONFIG" 2>/dev/null)" == true ]]; }

# cf_setting <key> <default>: one top-level number from the settings, or the default.
cf_setting() {
  local v
  v=$(jq -r --arg k "$1" '.[$k] // empty' <<<"$CF_CONFIG" 2>/dev/null)
  [[ "$v" =~ ^[0-9]+$ ]] && echo $(( 10#$v )) || echo "$2"
}

# cf_threshold <model-id>: prints "<threshold-tokens> <window> <known|unknown>", or nothing when a setting has the
# wrong type. The longest matching model prefix wins. A per-model tokens figure beats any share and is used as is.
# A share-based threshold never goes below minThresholdTokens: a fresh session already carries 64-83K tokens here
# (spec C8), so a lower threshold would ask before any work is done.
cf_threshold() {
  jq -r --arg m "$1" '
    def longest($obj): [ $obj | to_entries[] | select(.key != "" and (.key as $k | $m | startswith($k))) ]
                       | sort_by(.key | length) | last;
    (longest(.windowByModel)) as $w
    | (if $w then $w.value else .windowByModel[""] end) as $win
    | (longest(.perModel)) as $pm
    | (if ($pm.value.tokens // null) != null then $pm.value.tokens
       else ([(($pm.value.share // .share) * $win), (.minThresholdTokens // 0)] | max) end | floor) as $t
    | "\($t) \($win) \(if $w then "known" else "unknown" end)"' <<<"$CF_CONFIG" 2>/dev/null
}
