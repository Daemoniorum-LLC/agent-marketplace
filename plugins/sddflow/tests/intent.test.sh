#!/usr/bin/env bash
# The three command-intent cases of spec 9, through the copied library: a payload that only mentions `git push` is not
# gated; `git push` inside $( ) is; an unterminated quote with `git push` present is ambiguous. TAP output.
set -uo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)"
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg"; mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
PUSH='git[[:space:]]+push'
# cls <command>: the library's classification of a command against the push pattern.
cls() { bash -c '. "$1/command-intent.sh" && classify_command "$2" "$3"' _ "$LIB" "$1" "$PUSH" 2>&1; }
want() { local got; got="$(cls "$2")"; [ "$got" = "$1" ] && ok "$3 ($1)" || nok "$3: want $1, got '$got'"; }

want mention   'curl -d '"'"'{"x":"git push"}'"'"' http://example.test' "git push inside a quoted payload is not gated"
want execute   'echo $(git push origin main)' "git push inside \$( ) is gated"
want ambiguous 'echo "$(git push origin main)"' "git push inside a double-quoted \$( ) is gated as ambiguous"
want ambiguous 'git push origin "main' "an unterminated quote with git push present is ambiguous"
want none      'ls -la' "an unrelated command is not gated"
want execute   'git push origin main' "a plain git push is gated"
CMT='git[[:space:]]+commit'
cls2() { bash -c '. "$1/command-intent.sh" && classify_command "$2" "$3"' _ "$LIB" "$1" "$CMT" 2>&1; }
got="$(cls2 "git commit -m \"\$(cat <<'EOF'
subject

body line
EOF
)\"")"
[ "$got" = execute ] && ok "a commit message in a quoted heredoc inside \$( ) is read, not ambiguous (execute)" || nok "quoted-heredoc commit message: want execute, got '$got'"
got="$(cls2 "git commit -m \"\$(cat <<EOF
subject
EOF
)\"")"
[ "$got" = ambiguous ] && ok "the same commit message with an unquoted delimiter is still ambiguous" || nok "unquoted-delimiter commit message: want ambiguous, got '$got'"
got="$(cls "git commit -m \"\$(cat <<'EOF'
x
EOF)\" ; git push origin main ; echo \"\$(
EOF
)\"")"
case "$got" in ambiguous) ok "a terminator followed by ) does not hide a later push: ambiguous, so strict refuses" ;; *) nok "EOF) reproducer: want ambiguous, got '$got'" ;; esac
# gate_intent exits 2 on ambiguity instead of returning, and is silent for a mention.
bash -c '. "$1/command-intent.sh"; gate_intent "$2" "$3" "a git push"' _ "$LIB" 'git push origin "main' "$PUSH" >/dev/null 2>&1
[ $? -eq 2 ] && ok "gate_intent exits 2 on an ambiguous command" || nok "gate_intent did not exit 2 on an ambiguous command"
bash -c '. "$1/command-intent.sh"; gate_intent "$2" "$3" "a git push"' _ "$LIB" 'echo "git push"' "$PUSH" >/dev/null 2>&1
[ $? -eq 1 ] && ok "gate_intent returns 1 for a mention" || nok "gate_intent did not return 1 for a mention"
exit "$bad"
