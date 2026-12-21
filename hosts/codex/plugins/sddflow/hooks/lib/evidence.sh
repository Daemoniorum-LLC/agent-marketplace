# Evidence helpers (spec 3.3 F5, section 5). Sourced; sets no shell options. These read files and git objects and write
# nothing (I3, I4). Facts are printed as "<state>|<value>", state = inferred(how) | fallback(which) | failed(why).

# infer_evidence_dir <repo> <branch>: F5. Under the git common directory, one directory per branch (slashes to dashes);
# SDDFLOW_EVIDENCE_DIR in the user's own environment points it elsewhere, and then it must be a writable directory.
infer_evidence_dir() {
  local repo="$1" branch="$2" c
  if [ -n "${SDDFLOW_EVIDENCE_DIR:-}" ]; then
    if [ -d "$SDDFLOW_EVIDENCE_DIR" ] && [ -w "$SDDFLOW_EVIDENCE_DIR" ]; then
      echo "inferred(SDDFLOW_EVIDENCE_DIR)|$SDDFLOW_EVIDENCE_DIR"
    else
      echo "failed(SDDFLOW_EVIDENCE_DIR=$SDDFLOW_EVIDENCE_DIR is not a writable directory)|$SDDFLOW_EVIDENCE_DIR"
    fi
    return 0
  fi
  c="$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || { echo "failed(no git directory for $repo)|"; return 1; }
  [ -n "$branch" ] || branch=detached
  echo "inferred(git directory)|$c/sddflow/${branch//\//-}"
}

# evidence_commit_time <repo> <scope>: epoch seconds of the newest commit in scope; empty when the scope has none.
evidence_commit_time() { git -C "$1" log -1 --format=%ct "$2" -- 2>/dev/null; }

# evidence_freshness <repo> <file> <scope>: "missing|", "no-commits|<file epoch>|", "fresh|<file>|<commit>" or
# "stale|<file>|<commit>". Fresh means at least as new as the latest commit in scope; whole seconds, as git records them.
evidence_freshness() {
  local mt ct
  [ -f "$2" ] || { echo "missing|"; return 0; }
  mt="$(stat -c %Y "$2" 2>/dev/null || stat -f %m "$2")"; ct="$(evidence_commit_time "$1" "$3")"
  [ -n "$ct" ] || { echo "no-commits|$mt|"; return 0; }
  if [ "$mt" -ge "$ct" ]; then echo "fresh|$mt|$ct"; else echo "stale|$mt|$ct"; fi
}

# evidence_spec_status <file>: the value of the **Status:** line in the header (the first 30 lines); returns 1 with no
# output when there is none. A spec with no status line, or with status Draft, is not approved (R1).
evidence_spec_status() {
  local line
  line="$(sed -n '1,30p' "$1" 2>/dev/null | grep -m1 -E '^\*\*Status:\*\*')" || return 1
  line="${line#\*\*Status:\*\*}"; line="${line#"${line%%[![:space:]]*}"}"; line="${line%"${line##*[![:space:]]}"}"
  printf '%s\n' "$line"
}

# evidence_unfilled <file>: returns 0 when the file is an unfilled template (section 5): nothing but headings,
# placeholders (<...>, [...], TODO, TBD), comments, label-only lines and the header and separator of a table. An
# empty or unreadable file is unfilled.
evidence_unfilled() {
  [ -s "$1" ] || return 0
  ! awk '
    /<!--/ && !/-->/ { c = 1; next }
    c { if (/-->/) c = 0; next }
    { gsub(/<!--.*-->/, "") }
    /^[[:space:]]*$/ { t = 0; next }
    /^[[:space:]]*#+([[:space:]]|$)/ { t = 0; next }
    /^[[:space:]]*\|/ {
      if (!t) { t = 1; next }
      if ($0 ~ /^[[:space:]|:-]+$/) next
      found = 1; exit
    }
    { t = 0; s = $0
      gsub(/<[^>]*>/, "", s); gsub(/\[[^]]*\]/, "", s); gsub(/[*_`>]/, "", s)
      sub(/^[[:space:]+-]+/, "", s)
      if (s ~ /^[A-Za-z][A-Za-z0-9 \/-]*:[[:space:]]*$/) next
      u = toupper(s); gsub(/[^[:alnum:]]/, "", u)
      if (u == "" || u == "TODO" || u == "TBD" || u == "FIXME") next
      found = 1; exit }
    END { exit !found }' "$1"
}

# evidence_sha_in_scope <repo> <file> <scope>: "ok|<sha as written>" when the file names a commit that is in scope,
# "outside|<shas>" when it names real commits only outside it, "none|" when it names no commit.
evidence_sha_in_scope() {
  local repo="$1" tok full inscope outside=""
  inscope="$(git -C "$repo" rev-list "$3" 2>/dev/null)"
  for tok in $(grep -oE '\b[0-9a-f]{7,40}\b' "$2" 2>/dev/null | awk '!seen[$0]++'); do
    full="$(git -C "$repo" rev-parse -q --verify "$tok^{commit}" 2>/dev/null)" || continue
    if grep -qx "$full" <<<"$inscope"; then echo "ok|$tok"; return 0; fi
    outside="${outside:+$outside }$tok"
  done
  if [ -n "$outside" ]; then echo "outside|$outside"; else echo "none|"; fi
}

# evidence_record_block <file>: prints the text of the last `<!-- sddflow-record ... -->` block in the file (3.9), the
# JSON the record's schema is checked against. It does not validate: a block that is not JSON is printed as it is.
# The last opener decides: when the block it opens is never closed, it returns 1 with no output, and never falls back
# to an earlier complete block, which would be older evidence. It also returns 1 with no output when there is no opener.
# The opener starts a line (leading whitespace allowed); an opener after other text on its line is no block. The block
# ends at the first -->, as an HTML comment does, even inside a JSON string: the text printed is then not JSON and
# can never pass its schema. So a record writer never puts --> in the JSON; it writes > inside a string as \u003e.
evidence_record_block() {
  awk '
    !inb && /^[[:space:]]*<!--[[:space:]]*sddflow-record([[:space:]]|$)/ {
      l = $0; sub(/^[[:space:]]*<!--[[:space:]]*sddflow-record/, "", l)
      found = 0; last = ""
      if (l ~ /-->/) { sub(/-->.*/, "", l); last = l; found = 1 } else { cur = l; inb = 1 }
      next }
    inb && /-->/ { l = $0; sub(/-->.*/, "", l); last = cur "\n" l; found = 1; inb = 0; next }
    inb { cur = cur "\n" $0 }
    END { if (!found) exit 1; print last }' "$1" 2>/dev/null
}

# evidence_blob_hash <repo> <path> <moment> [<sha>]: the git blob id of the bytes a rule compares (3.10 "Hash"), printed
# as "<source>|<blob id>", source = staged | commit(<short sha>) | disk, so a message can say which hash came from where.
# moment commit: the staged blob when the path is in the index, else the file on disk. moment push or pr: the blob at
# <sha>:<path>, whatever the index and the disk hold. A path is repo-relative; an absolute path inside the repo is made
# so, and one outside it (a spec in the evidence dir) is hashed from disk at every moment. The git dir and the git
# common dir are outside the repo even when they sit under the toplevel, as the default evidence dir does. Returns 1 with
# "failed(<why>)|" when there is nothing to hash. It writes nothing: no object (hash-object without -w), no index entry.
evidence_blob_hash() {
  local repo="$1" p="$2" m="$3" sha="${4:-}" top gd gc id short
  case "$m" in commit | push | pr) ;; *) echo "failed(unknown moment '$m'; commit, push or pr)|"; return 1 ;; esac
  top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || { echo "failed(not a git repository: $repo)|"; return 1; }
  gd="$(git -C "$top" rev-parse --absolute-git-dir 2>/dev/null)"
  gc="$(git -C "$top" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
  case "$p" in
    "$top"/*) case "$p" in "${gd:-/nonexistent}"/* | "${gc:-/nonexistent}"/*) ;; *) p="${p#"$top"/}" ;; esac ;;
  esac
  case "$p" in
    /*)
      [ -f "$p" ] && id="$(git -C "$top" hash-object -- "$p" 2>/dev/null)" && [ -n "$id" ] \
        || { echo "failed(no file to hash at $p)|"; return 1; }
      echo "disk|$id"; return 0 ;;
  esac
  if [ "$m" = commit ]; then
    if id="$(git -C "$top" rev-parse -q --verify ":$p" 2>/dev/null)"; then echo "staged|$id"; return 0; fi
    [ -f "$top/$p" ] && id="$(git -C "$top" hash-object -- "$p" 2>/dev/null)" && [ -n "$id" ] \
      || { echo "failed($p is neither in the index nor on disk)|"; return 1; }
    echo "disk|$id"; return 0
  fi
  [ -n "$sha" ] && short="$(git -C "$top" rev-parse -q --verify --short "$sha^{commit}" 2>/dev/null)" \
    || { echo "failed(no commit to read $p from at $m: '${sha}')|"; return 1; }
  id="$(git -C "$top" rev-parse -q --verify "$sha:$p" 2>/dev/null)" && [ "$(git -C "$top" cat-file -t "$id" 2>/dev/null)" = blob ] \
    || { echo "failed($p is not a file in commit $short)|"; return 1; }
  echo "commit($short)|$id"
}
