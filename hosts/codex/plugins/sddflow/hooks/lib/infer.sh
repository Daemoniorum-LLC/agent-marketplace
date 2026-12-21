# Inference F1 to F4, F6 to F8 (spec 3.3); F5 is in evidence.sh. Sourced; sets no shell options. Every function prints one
# line "<state>|<value>", state = inferred(how) | fallback(which) | failed(why), so a wrong inference is visible before it
# decides anything. Every git call names its repo with -C (I7). Nothing here runs a test, a build or a review (I4).
# Paths are printed as they are, never quoted and escaped, so a name with a non-ASCII character is the file that exists.
git() { command git -c core.quotepath=off "$@"; }
_SDDFLOW_INFER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$_SDDFLOW_INFER_DIR/gated-repo.sh" || return 1
# shellcheck source=/dev/null
. "$_SDDFLOW_INFER_DIR/ledger.sh" || return 1

# infer_repo <command> <verb-pattern>: F1. The repo the command acts on: git -C, a leading cd, else the hook's cwd.
infer_repo() {
  local out dir top how deq
  if ! out="$(gated_git_dir "$1" "$2")"; then
    out="${out#!}"; echo "failed(${out%%|*}: ${out#*|})|"; return 1
  fi
  dir="$out"
  top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || { echo "failed(not a git repository: $dir)|"; return 1; }
  deq="$(command_skeleton_dequoted "$1")"
  if grep -qE 'git[[:space:]]+-C[[:space:]]' <<<"$deq"; then how="git -C"
  elif grep -qE '(^|[;&|[:space:]])cd[[:space:]]' <<<"$deq"; then how="leading cd"
  else how="hook cwd"; fi
  echo "inferred($how)|$top"
}

_infer_branch() { git -C "$1" symbolic-ref -q --short HEAD 2>/dev/null; }

# infer_base <repo>: F2. The branch's upstream target (unless that is the branch's own remote copy, which is where it is
# pushed, not what it is based on), else origin/HEAD, else the first of develop, main, master (remote, then local).
infer_base() {
  local repo="$1" branch up remote short b ref
  branch="$(_infer_branch "$repo")"
  if [ -n "$branch" ] && up="$(git -C "$repo" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
    remote="$(git -C "$repo" config "branch.$branch.remote" 2>/dev/null)"
    short="$up"; [ -n "$remote" ] && [ "$remote" != . ] && short="${up#"$remote"/}"
    [ "$short" != "$branch" ] && { echo "inferred(upstream)|$up"; return 0; }
  fi
  if ref="$(git -C "$repo" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)"; then echo "inferred(origin/HEAD)|$ref"; return 0; fi
  for b in develop main master; do
    git -C "$repo" show-ref -q --verify "refs/remotes/origin/$b" && { echo "fallback(origin/$b)|origin/$b"; return 0; }
  done
  for b in develop main master; do
    git -C "$repo" show-ref -q --verify "refs/heads/$b" && { echo "fallback($b)|$b"; return 0; }
  done
  echo "failed(no base branch found)|"; return 1
}

# infer_scope <repo> <base>: F3. The commits this work adds, as a range git understands. On the base branch itself, or
# with no base or no merge-base: the unpushed commits (@{upstream}..HEAD), else the HEAD commit alone (HEAD^!).
infer_scope() {
  local repo="$1" base="$2" branch short mb up
  git -C "$repo" rev-parse -q --verify HEAD >/dev/null 2>&1 || { echo "fallback(no commits yet; the staged diff only)|"; return 0; }
  branch="$(_infer_branch "$repo")"
  if [ -n "$base" ]; then
    short="${base#origin/}"
    if [ "$branch" != "$short" ] && mb="$(git -C "$repo" merge-base "$base" HEAD 2>/dev/null)"; then
      echo "inferred(merge-base with $base)|$mb..HEAD"; return 0
    fi
  fi
  if up="$(git -C "$repo" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
    echo "fallback(@{upstream}..HEAD)|$up..HEAD"
  else
    echo "fallback(HEAD alone)|HEAD^!"
  fi
}

# infer_key <branch>: F4. A ticket key from the branch name (letters, a dash, digits), else issue-<n> or gh-<n>, else a leading <n>-.
infer_key() {
  local b="$1" m
  if m="$(grep -oE '[[:upper:]][[:upper:][:digit:]]+[-][[:digit:]]+' <<<"$b" | head -1)" && [ -n "$m" ]; then echo "inferred(ticket key in the branch name)|$m"; return 0; fi
  if m="$(grep -oE '(^|[^A-Za-z0-9])issue-[0-9]+' <<<"$b" | head -1 | grep -oE 'issue-[0-9]+')" && [ -n "$m" ]; then echo "inferred(issue-<n> in the branch name)|$m"; return 0; fi
  if m="$(grep -oE '(^|[^A-Za-z0-9])gh-[0-9]+' <<<"$b" | head -1 | grep -oE 'gh-[0-9]+')" && [ -n "$m" ]; then echo "inferred(gh-<n> in the branch name)|$m"; return 0; fi
  if m="$(grep -oE '(^|/)[0-9]+-' <<<"$b" | head -1 | grep -oE '[0-9]+')" && [ -n "$m" ]; then echo "inferred(leading number)|#$m"; return 0; fi
  echo "failed(no ticket key in the branch name)|"; return 1
}

_SDDFLOW_SPECS_DIRS="docs/specs specs docs/spec spec docs/design docs/rfcs rfcs"

# infer_spec <repo> <scope> <key> <evidence-dir>: F6. First found: SPEC.md in the evidence dir; a file under the specs
# dir added or changed in scope or staged; a file under it whose name, then text, has the ticket key.
infer_spec() {
  local repo="$1" scope="$2" key="$3" ev="$4" top d sd="" f searched kre p
  [ -f "$ev/SPEC.md" ] && { echo "inferred(SPEC.md in the evidence dir)|$ev/SPEC.md"; return 0; }
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || { echo "failed(not a git repository)|"; return 1; }
  for d in $_SDDFLOW_SPECS_DIRS; do [ -d "$top/$d" ] && { sd="$d"; break; }; done
  searched="searched: SPEC.md in $ev"
  if [ -n "$sd" ]; then
    f="$([ -n "$scope" ] && git -C "$repo" log --name-only --diff-filter=AM --format= "$scope" -- "$sd" 2>/dev/null | grep -Ev -- '-(human|decisions)\.md$' | sort -u | while read -r p; do [ -f "$top/$p" ] && echo "$p"; done | head -1)"
    [ -n "$f" ] && { echo "inferred(added or changed under $sd in scope)|$top/$f"; return 0; }
    f="$(git -C "$repo" diff --cached --name-only --diff-filter=AM -- "$sd" 2>/dev/null | grep -Ev -- '-(human|decisions)\.md$' | head -1)"
    [ -n "$f" ] && { echo "inferred(staged under $sd)|$top/$f"; return 0; }
    searched="$searched; files added or changed under $sd in scope or staged"
    if [ -n "$key" ]; then
      # the whole key: #12 is not #123, and a key ending in 1 is not one ending in 12, so the key may not be followed by a digit (name or text)
      kre="$(sed 's#[][\\.*^$+?(){}|/-]#\\&#g' <<<"$key")([^0-9]|$)"
      f="$(find "$top/$sd" -type f 2>/dev/null | grep -Ev -- '-(human|decisions)\.md$' | sort | while IFS= read -r p; do grep -qE -- "$kre" <<<"${p##*/}" && { echo "$p"; break; }; done)"
      [ -n "$f" ] && { echo "inferred(ticket key $key in a spec file name)|$f"; return 0; }
      f="$(grep -rIlE -- "$kre" "$top/$sd" 2>/dev/null | grep -Ev -- '-(human|decisions)\.md$' | sort | head -1)"
      [ -n "$f" ] && { echo "inferred(ticket key $key in a spec file's text)|$f"; return 0; }
      searched="$searched; files under $sd whose name or text has $key"
    else
      searched="$searched; no ticket key to look up"
    fi
  else
    searched="$searched; no specs dir (looked for $_SDDFLOW_SPECS_DIRS)"
  fi
  echo "failed($searched)|"; return 1
}

# _infer_manifest <top> <file>...: true when any of the files exists.
_infer_manifest() { local top="$1" f; shift; for f in "$@"; do [ -e "$top/$f" ] && return 0; done; return 1; }

# _infer_gate_segment <top> <segment>: prints what the segment is when it starts a known runner and the repo has that
# runner's manifest; returns 1 otherwise.
_infer_gate_segment() {
  local top="$1" s="$2" w t a p
  s="$(sed -E 's/^[[:space:]]+//; s/^([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)+//' <<<"$s")"
  w="$(awk '{print $1 " " $2}' <<<"$s")"
  if [[ "$s" =~ ^(npm|pnpm|yarn|bun)[[:space:]]+(test|run[[:space:]]+(test|lint|typecheck|check))([[:space:]]|$) ]]; then
    _infer_manifest "$top" package.json && { echo "$w with package.json"; return 0; }
  elif [[ "$s" =~ ^cargo[[:space:]]+(test|clippy)([[:space:]]|$) ]]; then _infer_manifest "$top" Cargo.toml && { echo "$w with Cargo.toml"; return 0; }
  elif [[ "$s" =~ ^go[[:space:]]+(test|vet)([[:space:]]|$) ]]; then _infer_manifest "$top" go.mod && { echo "$w with go.mod"; return 0; }
  elif [[ "$s" =~ ^(pytest|tox|ruff|python3?[[:space:]]+-m[[:space:]]+pytest)([[:space:]]|$) ]]; then
    _infer_manifest "$top" pyproject.toml pytest.ini tox.ini setup.cfg && { echo "$w with a python manifest"; return 0; }
  elif [[ "$s" =~ ^make[[:space:]] ]]; then
    for a in ${s#make}; do case "$a" in -*) ;; *) t="$a"; break ;; esac; done
    case "${t:-}" in test | check | ci | lint) grep -qE "^$t[[:space:]]*:" "$top/Makefile" 2>/dev/null && { echo "make $t with that Makefile target"; return 0; } ;; esac
  elif [[ "$s" =~ ^(\./)?gradlew[[:space:]]+(test|check)([[:space:]]|$) ]]; then _infer_manifest "$top" gradlew build.gradle build.gradle.kts && { echo "$w with a gradle build"; return 0; }
  elif [[ "$s" =~ ^mvn[[:space:]]+(test|verify)([[:space:]]|$) ]]; then _infer_manifest "$top" pom.xml && { echo "$w with pom.xml"; return 0; }
  elif [[ "$s" =~ ^dotnet[[:space:]]+test([[:space:]]|$) ]]; then compgen -G "$top/*.sln" >/dev/null || compgen -G "$top/*.csproj" >/dev/null && { echo "dotnet test with a solution or project"; return 0; }
  elif [[ "$s" =~ ^ctest([[:space:]]|$) ]]; then _infer_manifest "$top" CMakeLists.txt && { echo "ctest with CMakeLists.txt"; return 0; }
  elif [[ "$s" =~ ^((bash|sh)[[:space:]]+)?(\./)?(tests/run\.sh|scripts/test[^[:space:]]*)([[:space:]]|$) ]]; then
    p="${BASH_REMATCH[4]}"; [ -f "$top/$p" ] && { echo "$p in the repo"; return 0; }
  fi
  return 1
}

# infer_gate_command <repo> <command>: F7, recognition only. Returns 0 and prints inferred(...)|<command> when a segment
# of the command starts a known runner and the repo has its manifest; fallback(declared)|<command> when it was declared
# for the branch with sddflow:record; else failed(...) and 1. Recording a Run is observe.sh's job.
infer_gate_command() {
  local repo="$1" cmd="$2" top sk seg what d
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || { echo "failed(not a git repository)|"; return 1; }
  sk="$(command_skeleton "$cmd")"
  if [ "$sk" != "GATE-AMBIGUOUS" ]; then
    while IFS= read -r seg; do
      [ -n "${seg//[[:space:]]/}" ] || continue
      what="$(_infer_gate_segment "$top" "$seg")" && { echo "inferred($what)|$cmd"; return 0; }
    done < <(tr '&|;' '\n\n\n' <<<"$sk")
  fi
  while IFS= read -r d; do
    [ -n "$d" ] && [ "$d" = "$cmd" ] && { echo "fallback(declared)|$cmd"; return 0; }
  done < <(ledger_declared_gates "$repo" "$(_infer_branch "$repo")")
  echo "failed(no gate command recognised or declared)|"; return 1
}

_SDDFLOW_RULES_FILES="docs/PROJECT-RULES.md PROJECT-RULES.md .github/PROJECT-RULES.md"

# infer_rules_file <repo>: F8. The first of docs/PROJECT-RULES.md, PROJECT-RULES.md, .github/PROJECT-RULES.md that is
# tracked, meaning in the index (staged counts; a file only on disk does not), printed repo-relative. None is
# fallback(none), never a failure. CLAUDE.md and AGENTS.md are never the rule file: prose for one harness, no rule ids.
infer_rules_file() {
  local top f
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || { echo "failed(not a git repository)|"; return 1; }
  for f in $_SDDFLOW_RULES_FILES; do
    [ "$(git -C "$top" ls-files --full-name -- ":(literal)$f" 2>/dev/null)" = "$f" ] && { echo "inferred(tracked)|$f"; return 0; }
  done
  echo "fallback(none)|"
}
