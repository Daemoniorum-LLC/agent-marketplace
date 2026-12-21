#!/usr/bin/env bash
# The command classifier (hooks/lib/command-skeleton.awk), spec 3.5: a quoted heredoc inside a command substitution
# inside a double-quoted string is read; every other nested context stays GATE-AMBIGUOUS. TAP output.
set -uo pipefail
AWK="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)/command-skeleton.awk"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
skel() { printf '%s' "$1" | awk -v RS='\0' -f "$AWK"; }
# read <description> <command>: the skeleton is not ambiguous and carries no word from the heredoc body.
read_() {
  local got; got="$(skel "$2")"
  if [ "$got" = "GATE-AMBIGUOUS" ]; then nok "$1: got GATE-AMBIGUOUS"
  elif [[ "$got" == *"git push"* || "$got" == *BODYWORD* ]]; then nok "$1: body leaked into skeleton: $got"
  else ok "$1"; fi
}
# exact <description> <command> <skeleton>
exact() { local got; got="$(skel "$2")"; [ "$got" = "$3" ] && ok "$1" || nok "$1: want '$3', got '$got'"; }
amb() { local got; got="$(skel "$2")"; [ "$got" = "GATE-AMBIGUOUS" ] && ok "$1" || nok "$1: want GATE-AMBIGUOUS, got '$got'"; }
NL=$'\n'; TAB=$'\t'

exact "single-quoted delimiter is read" "git commit -m \"\$(cat <<'EOF'${NL}BODYWORD msg${NL}EOF${NL})\"" "git commit -m  <Q> "
exact "double-quoted delimiter is read" "git commit -m \"\$(cat <<\"EOF\"${NL}BODYWORD msg${NL}EOF${NL})\"" "git commit -m  <Q> "
exact "<<- with a tab-indented terminator is read" "git commit -m \"\$(cat <<-'EOF'${NL}${TAB}BODYWORD msg${NL}${TAB}EOF${NL})\"" "git commit -m  <Q> "
exact "blanks and newlines between terminator and ) are read" "git commit -m \"\$(cat <<'EOF'${NL}BODYWORD${NL}EOF${NL}${NL}  ${NL})\"" "git commit -m  <Q> "
exact "blanks around cat are read" "git commit -m \"\$( cat  <<  'EOF'${NL}BODYWORD${NL}EOF${NL})\"" "git commit -m  <Q> "
amb "a body line starting with the delimiter and not exactly it (EOF)) stays ambiguous: bash ends the body there, the classifier would not" "git commit -m \"\$(cat <<'EOF'${NL}BODYWORD${NL}EOF)\""
exact "text before and after the form in the string is ordinary text" "git commit -m \"title: \$(cat <<'EOF'${NL}BODYWORD${NL}EOF${NL}) tail\" --amend" "git commit -m  <Q>  --amend"
read_ "a git push line inside the body is not in the skeleton" "git commit -m \"\$(cat <<'EOF'${NL}git push origin main${NL}EOF${NL})\""
exact "a command after the string is still scanned" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF${NL})\" && git push" "git commit -m  <Q>  && git push"

amb "an unquoted delimiter stays ambiguous (body runs a substitution)" "git commit -m \"\$(cat <<EOF${NL}\$(git push origin main)${NL}EOF${NL})\""
amb "an unquoted delimiter stays ambiguous (plain body)" "git commit -m \"\$(cat <<EOF${NL}plain${NL}EOF${NL})\""
amb "a command other than cat stays ambiguous" "git commit -m \"\$(tee <<'EOF'${NL}x${NL}EOF${NL})\""
amb "an extra argument to cat stays ambiguous" "git commit -m \"\$(cat file <<'EOF'${NL}x${NL}EOF${NL})\""
amb "text between the terminator and ) stays ambiguous" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF${NL}; git push)\""
amb "a second << on the marker line stays ambiguous" "git commit -m \"\$(cat <<'EOF' <<'TWO'${NL}x${NL}EOF${NL}y${NL}TWO${NL})\""
amb "a command on the marker line stays ambiguous (terminator directly before the paren)" "git commit -m \"\$(cat <<'EOF'; git push origin main${NL}x${NL}EOF${NL})\""
amb "a second << on the marker line stays ambiguous (terminator directly before the paren)" "git commit -m \"\$(cat <<'EOF' <<'TWO'${NL}x${NL}EOF${NL})\""
amb "reproducer: EOF) ends the body in bash, so a later push must not be hidden" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF)\" ; git push origin main ; echo \"\$(${NL}EOF${NL})\""
amb "the same with EOF ) (a blank before the paren)" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF )\" ; git push origin main ; echo \"\$(${NL}EOF${NL})\""
amb "the same with <<- and a tab-indented EOF)" "git commit -m \"\$(cat <<-'EOF'${NL}x${NL}${TAB}EOF)\" ; git push origin main ; echo \"\$(${NL}EOF${NL})\""
amb "a body line EOFx before a real terminator stays ambiguous (conservative rule)" "git commit -m \"\$(cat <<'EOF'${NL}EOFx${NL}EOF${NL})\""
amb "an unterminated body stays ambiguous" "git commit -m \"\$(cat <<'EOF'${NL}x${NL})\""
amb "a second \$( in the same string stays ambiguous" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF${NL}) \$(git push)\""
amb "a backtick in the same string stays ambiguous" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF${NL}) \`git push\`\""
amb "a \${ in the same string stays ambiguous" "git commit -m \"\$(cat <<'EOF'${NL}x${NL}EOF${NL}) \${HOME}\""
amb "a plain \$( with no heredoc stays ambiguous" 'echo "$(git push origin main)"'
exit "$bad"
