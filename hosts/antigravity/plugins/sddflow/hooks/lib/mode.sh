# Mode resolution (spec 3.1). Sourced; sets no shell options.
#
# sddflow_resolve_mode prints one line, "<mode>|<source>|<unknown-value>", plus "|<note>" when there is one:
#   mode     learn | strict | autonomous | off
#   source   env | file | default
#   unknown  empty, or the value that was set but not understood (the mode is then strict, never silently learn)
#   note     only when gates.json exists and jq is missing: the mode is strict and the note says jq is needed to read the file
# First match wins: SDDFLOW_MODE in the environment, then sddflow.mode in the user-level gates.json that general-gates
# also reads, then learn. An empty variable, and an absent, unreadable or unparseable file, mean "not set".

sddflow_config_path() { echo "${XDG_CONFIG_HOME:-${HOME:-}/.config}/agent-tools/gates.json"; }

sddflow_resolve_mode() {
  local raw="" src=default cfg lower
  if [ -n "${SDDFLOW_MODE:-}" ]; then
    raw="$SDDFLOW_MODE"; src=env
  else
    cfg="$(sddflow_config_path)"
    if [ -r "$cfg" ] && ! command -v jq >/dev/null 2>&1; then
      echo "strict|file||jq is needed to read $cfg, so a mode set there cannot be read; treated as strict"; return 0
    fi
    if [ -r "$cfg" ]; then
      raw="$(jq -r '(.sddflow | objects | .mode) as $m | if $m == null then "" else ($m | tostring) end' "$cfg" 2>/dev/null)" || raw=""
      [ -n "$raw" ] && src=file
    fi
  fi
  [ -n "$raw" ] || { echo "learn|default|"; return 0; }
  lower="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    learn | strict | autonomous | off) echo "$lower|$src|" ;;
    *) echo "strict|$src|$raw" ;;
  esac
}
