#!/usr/bin/env bash
# Mode resolution (spec 3.1): env, then gates.json sddflow.mode, then learn; case-insensitive; an unknown value is
# strict and is reported; an absent or unreadable file is "not set". The environment is pinned (I8). TAP output.
set -uo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)"
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'chmod -R u+rw "$T" 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg"; mkdir -p "$HOME" "$XDG_CONFIG_HOME/agent-tools"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
CFG="$XDG_CONFIG_HOME/agent-tools/gates.json"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# t <want "mode|source|bad"> <description>: resolves in a fresh shell so nothing leaks between cases.
t() {
  local got; got="$(bash -c '. "$1/mode.sh" && sddflow_resolve_mode' _ "$LIB" 2>&1)"
  [ "$got" = "$1" ] && ok "$2" || nok "$2: want '$1', got '$got'"
}

t "learn|default|" "no env, no file: learn"
for m in learn strict autonomous off; do export SDDFLOW_MODE="$m"; t "$m|env|" "env $m"; done
export SDDFLOW_MODE=AuToNoMoUs; t "autonomous|env|" "env value is case-insensitive"
export SDDFLOW_MODE=stricct;     t "strict|env|stricct" "an unknown env value is strict and is named"
unset SDDFLOW_MODE

echo '{"sddflow":{"mode":"autonomous"}}' > "$CFG"; t "autonomous|file|" "gates.json sddflow.mode is read"
echo '{"sddflow":{"mode":"OFF"}}' > "$CFG";        t "off|file|" "gates.json value is case-insensitive"
export SDDFLOW_MODE=learn; t "learn|env|" "env beats the file"; unset SDDFLOW_MODE
export SDDFLOW_MODE="";    t "off|file|" "an empty env value is not set"; unset SDDFLOW_MODE
echo '{"sddflow":{"mode":"relaxed"}}' > "$CFG";   t "strict|file|relaxed" "an unknown file value is strict and is named"
echo '{"sddflow":{"mode":true}}' > "$CFG";        t "strict|file|true" "a non-string file value is strict and is named"
echo '{"sddflow":{"mode":false}}' > "$CFG";       t "strict|file|false" "a false file value is not treated as unset"
echo '{"sddflow":{}}' > "$CFG";                   t "learn|default|" "a file with no sddflow.mode is not set"
echo '{"gates":{"x":{"enabled":false}}}' > "$CFG"; t "learn|default|" "a file with only gates is not set"
echo '{"sddflow":"strict"}' > "$CFG";             t "learn|default|" "a non-object sddflow key is not set"
echo 'not json {' > "$CFG";                       t "learn|default|" "unparseable gates.json is not set"
echo '{"sddflow":{"mode":"strict"}}' > "$CFG"; chmod 000 "$CFG"
if [ -r "$CFG" ]; then ok "unreadable-file case # SKIP running as a user that can read mode 000"; else t "learn|default|" "an unreadable gates.json is not set"; fi
chmod 600 "$CFG"; rm -f "$CFG";                 t "learn|default|" "an absent gates.json is not set"
# No jq: a gates.json that exists cannot be read, so it is not "not set"; the mode is strict and the messages say why
is() { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
NOJQ="$T/nojq"; mkdir -p "$NOJQ"; for d in /usr/bin /bin; do for f in "$d"/*; do b="${f##*/}"; [ "$b" = jq ] || [ -e "$NOJQ/$b" ] || ln -s "$f" "$NOJQ/$b" 2>/dev/null; done; done
nj() { PATH="$NOJQ" bash -c '. "$1/mode.sh"; sddflow_resolve_mode' _ "$LIB"; }
PATH="$NOJQ" command -v jq >/dev/null && nok "the jq-less PATH still finds jq" || ok "the jq-less PATH has no jq"
echo '{"sddflow":{"mode":"learn"}}' > "$CFG"; out="$(nj)"
is "${out%%|*}" strict "no jq, gates.json present: strict, whatever it says"; case "$out" in strict\|file\|\|*jq*"$CFG"*) ok "and the source is file and the note says jq is needed to read it" ;; *) nok "no note naming jq and the file: '$out'" ;; esac
out="$(SDDFLOW_MODE=learn nj)"; is "$out" "learn|env|" "no jq, SDDFLOW_MODE set: the variable wins"
rm -f "$CFG"; out="$(nj)"; is "$out" "learn|default|" "no jq and no gates.json: learn, by default"
# the gate and session start say it too: strict blocks, naming jq and the file
echo '{"sddflow":{"mode":"learn"}}' > "$CFG"
out="$(printf '{"tool_name":"Bash","cwd":"/","tool_input":{"command":"git commit -m x"}}' | PATH="$NOJQ" bash "$LIB/../gate.sh" 2>&1 >/dev/null)"; rc=$?
is "$rc" 2 "no jq, gates.json present: the gate exits 2"; case "$out" in *"jq is needed to read $CFG"*) ok "and says jq is needed to read the file" ;; *) nok "gate message lacks the note: '$out'" ;; esac
out="$(printf '{"cwd":"/"}' | PATH="$NOJQ" bash "$LIB/../session-start.sh" 2>&1)"
case "$out" in *"mode strict (gates.json)"*"jq is needed to read $CFG"*) ok "session start prints mode strict from gates.json and the note" ;; *) nok "session start lacks the note: '$out'" ;; esac
# strict with no jq blocks only the gated commands: anything else, including installing jq, runs
echo '{"sddflow":{"mode":"strict"}}' > "$CFG"
for c in "ls" "apt install jq" "git status"; do
  out="$(printf '{"tool_name":"Bash","cwd":"/","tool_input":{"command":"%s"}}' "$c" | PATH="$NOJQ" bash "$LIB/../gate.sh" 2>&1 >/dev/null)"; rc=$?
  is "$rc" 0 "no jq, strict: '$c' is not gated and exits 0"
done
for c in "git commit -m x" "git add -A && git push origin main" "gh pr create --title t"; do
  out="$(printf '{"tool_name":"Bash","cwd":"/","tool_input":{"command":"%s"}}' "$c" | PATH="$NOJQ" bash "$LIB/../gate.sh" 2>&1 >/dev/null)"; rc=$?
  is "$rc" 2 "no jq, strict: '$c' exits 2"; case "$out" in *jq*) ok "and the message names jq" ;; *) nok "no jq in the message: '$out'" ;; esac
done
echo '{"sddflow":{"mode":"learn"}}' > "$CFG"
out="$(printf '{"tool_name":"Bash","cwd":"/","tool_input":{"command":"git commit -m x"}}' | SDDFLOW_MODE=learn PATH="$NOJQ" bash "$LIB/../gate.sh" 2>&1 >/dev/null)"; rc=$?
is "$rc" 0 "no jq, learn: unchanged, exits 0"
rm -f "$CFG"
exit "$bad"
