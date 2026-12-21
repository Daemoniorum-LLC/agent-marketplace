#!/usr/bin/env bash
# clarify-check.sh <spec> [--mode <mode>] [--root <dir>] [--waiting]: the shape of a spec's decision list and clarifications
# (spec 19, 3.6, 3.7, 3.12). It reads form and what is written: it cannot see whether a key is right, whether a question is one fact
# or whether a decision is missing. A citation, path:line "text", is looked up under the repo root: --root, else the top of the
# git repo the spec is in, else the working directory.
# Each finding is one line, "C<n> line <number>: <what>". A citation whose file cannot be read is "could-not-look line <number>: ..."
# and is neither a finding nor a pass. Exit 0: no finding; 1: findings; 2: could not look (and no finding).
# --waiting prints "waiting" or "not-waiting" and checks nothing else: a draft waits when its Status is Draft and its last
# "### Round" holds a Q entry with no "A:" line (3.11). The one definition is waiting() below; the hooks ask it through this option.
set -uo pipefail
spec="" mode="" root="" only=""
while [ $# -gt 0 ]; do
  case "$1" in
    --mode) mode="${2:-}"; shift; [ $# -eq 0 ] || shift ;;
    --mode=*) mode="${1#*=}"; shift ;;
    --root) root="${2:-}"; shift; [ $# -eq 0 ] || shift ;;
    --root=*) root="${1#*=}"; shift ;;
    --waiting) only="waiting"; shift ;;
    -*) echo "usage: unknown option $1" >&2; exit 2 ;;
    *) [ -z "$spec" ] || { echo "usage: one spec at a time" >&2; exit 2; }; spec="$1"; shift ;;
  esac
done
[ -n "$spec" ] || { echo "usage: clarify-check.sh <spec> [--mode <mode>] [--root <dir>] [--waiting]" >&2; exit 2; }
[ -f "$spec" ] && [ -r "$spec" ] || { echo "could-not-look: cannot read $spec" >&2; exit 2; }
command -v awk >/dev/null 2>&1 || { echo "could-not-look: awk is not installed" >&2; exit 2; }

# awk reads a name with an equals sign in it as an assignment
case "$spec" in /*) ;; *) spec="./$spec" ;; esac
if [ -z "$root" ]; then
  root="$(git -C "$(dirname "$spec")" rev-parse --show-toplevel 2>/dev/null)" || root=""
  [ -n "$root" ] || root="$(pwd)"
fi

awk -v mode="$mode" -v root="$root" -v only="$only" '
function say(row, line, what) { if (only == "") { print row " line " line ": " what; found = 1 } }
# a cited file that cannot be read: not a finding and not a pass
function lookfail(line, what) { if (only == "") { print "could-not-look line " line ": " what; unlooked = 1 } }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
# the closed list of facets (3.6)
BEGIN { facets = "|name|arguments|input form|output content|output format|order|message|status|stored place|stored shape|lifetime|default|limit|members|users|compatibility|" }
# the Where cell, "<surface> / <facet>": the facet is the text after the last " / "; a surface holds no comma, "]" or pipe
function where_ok(w,    pos, start, j) {
  wsurf = ""; wfacet = ""; pos = 0; start = 1
  while ((j = index(substr(w, start), " / ")) > 0) { pos = start + j - 1; start = pos + 1 }
  if (!pos) return 0
  wsurf = trim(substr(w, 1, pos - 1)); wfacet = trim(substr(w, pos + 3))
  if (wsurf == "" || wfacet == "" || wsurf ~ /[,\]|]/) return 0
  return 1
}
function shq(x) { gsub(/'"'"'/, "'"'"'\\'"'"''"'"'", x); return "'"'"'" x "'"'"'" }
# a citation, <path>:<n> "<text>", is looked up under the repo root: the text must be a substring of exactly line n
function cite(s, no, id,    place, rest, k, text, path, ln, file, got, r, i) {
  s = trim(s); gsub(/\001/, "|", s)
  if (!match(s, /^[^" \t]+:[0-9]+[ \t]+"/)) { say("C6", no, id " cites no path:line with quoted text: <path>:<n> \"<text>\""); return }
  place = substr(s, 1, RLENGTH); sub(/[ \t]+"$/, "", place); rest = substr(s, RLENGTH + 1)
  k = 0; for (i = length(rest); i >= 1; i--) if (substr(rest, i, 1) == "\"" && (i == 1 || substr(rest, i - 1, 1) != "\\")) { k = i; break }
  if (!k) { say("C6", no, id " quotes text that is never closed in path:line \"<text>\""); return }
  text = substr(rest, 1, k - 1); gsub(/\\"/, "\"", text)
  if (trim(substr(rest, k + 1)) != "") { say("C6", no, id " has words after the closing quotation of its path:line \"<text>\""); return }
  if (text !~ /[^ \t]/) { say("C6", no, id " quotes no text at its path:line"); return }
  match(place, /:[0-9]+$/); path = substr(place, 1, RSTART - 1); ln = substr(place, RSTART + 1) + 0
  if (path ~ /^\// || path ~ /(^|\/)\.\.(\/|$)/ || ln < 1) { say("C6", no, id " cites " place ", which is not a path:line inside the repo (a relative path, no ..)"); return }
  file = root "/" path
  if (system("test -f " shq(file) " && test -r " shq(file)) != 0) { lookfail(no, id " cites " path ", which is not a file that can be read under " root); return }
  r = (getline got < file)
  if (r < 0) { lookfail(no, id " cites " path ", which cannot be read under " root); close(file); return }
  for (i = 2; r > 0 && i <= ln; i++) r = (getline got < file)
  close(file)
  if (r <= 0) { say("C6", no, id " quotes text that is not at " place ", which has no line " ln); return }
  sub(/\r$/, "", got)
  if (!index(got, text)) say("C6", no, id " quotes text that is not at " place)
}
# one table row of the decision list: | # | Where | Decision | Impact | Source |
function row(line, no,    c, n, i, id, text, impact, src, t, basis, cls, rest, replaced, key) {
  gsub(/\\\|/, "\001", line); line = trim(line); sub(/^\|/, "", line); sub(/\|$/, "", line)
  n = split(line, c, "|"); for (i = 1; i <= n; i++) c[i] = trim(c[i])
  if (c[1] == "#" && !header && !rows && tolower(c[4]) == "impact") { header = 1; return }
  for (i = 1; i <= n && c[i] ~ /^:?-+:?$/; i++) ;
  if (n > 0 && i > n) return
  rows++; id = c[1]; text = c[3]; impact = c[4]; src = c[5]
  dimp[id] = impact
  if (n != 5) say("C1", no, "a decision line needs five cells: id, where, decision, impact, source")
  if (id !~ /^D[0-9]+$/) say("C1", no, "a decision line with no id")
  else if (id in dline) say("C7", no, id " is used twice")
  else { dline[id] = no; dorder[++ndl] = id }
  if (impact !~ /^[123]$/) say("C1", no, id " has no impact (1, 2 or 3)")
  replaced = 0; t = text
  if (match(t, /\(replaced by [^)]*\)$/)) { lrep[id] = 1; nrep++; repto[nrep] = substr(t, RSTART + 13, RLENGTH - 14); repat[nrep] = no; repfrom[nrep] = id; replaced = 1 }
  else if (t ~ /replaced by D[0-9]+/) say("C7", no, id " says replaced by, not as \"(replaced by D<n>)\" at the end of the decision")
  # the Where cell: parsed as 3.6 says, one facet from the closed list, one live line to a surface and facet
  if (!where_ok(c[2])) say("C1", no, id " has a Where cell that is not \"<surface> / <facet>\" (a surface holds no comma, bracket or pipe): " c[2])
  else {
    lwhere[id] = wsurf " / " wfacet
    if (index(facets, "|" wfacet "|") == 0) {
      if (wfacet ~ /,|&|\+| and | or /) say("C10", no, id " has a Where cell that holds two facets: " wfacet)
      else say("C10", no, id " has the facet \"" wfacet "\", which is not in the closed list of facets")
    } else if (!replaced) {
      key = wsurf "\034" wfacet
      if (key in live) say("C10", no, id " has the same surface and facet as " live[key] ": " lwhere[id])
      else live[key] = id
    }
  }
  if (src ~ /^request:/ && src !~ /^request:[ \t]*"[^"]*[^" \t][^"]*"/) { say("C2", no, id " needs the words of the request in quotation marks: " src); return }
  if (src ~ /^request:[ \t]*[^ \t]/) { lkind[id] = "request"; return }
  if (src ~ /^found:/) { lkind[id] = "found"; rest = src; sub(/^found:[ \t]*/, "", rest); cite(rest, no, id); return }
  if (src ~ /^assumed([ \t(:]|$)/) {
    if (src !~ /^assumed \((pointer|none)\):[ \t]*[^ \t]/) { say("C1", no, id " has an assumed line that needs a class and a basis: assumed (pointer): <path:line> \"<text>\" or assumed (none): <basis>"); return }
    cls = src; sub(/^assumed \(/, "", cls); sub(/\).*$/, "", cls)
    basis = src; sub(/^[^:]*:[ \t]*/, "", basis)
    lkind[id] = "assumed"; lcls[id] = cls; lbasis[id] = basis; if (replaced) lrep[id] = 1
    # the fixed bases of 3.7 cite nothing
    if (cls == "pointer" && basis !~ /^out of scope until D[0-9]+ is built$/ && basis !~ /^earlier reply not in view$/ && basis !~ /^reply did not settle it/) cite(basis, no, id)
    if (!replaced) { nasm++; asmid[nasm] = id; asmat[nasm] = no; asmimp[nasm] = impact; asmbasis[nasm] = basis }
    return
  }
  if (src ~ /^open([ \t:(]|$)/) {
    if (src ~ /^open: Q[0-9]+ \(none\)$/) { cls = "none"; rest = "" }
    else if (src ~ /^open: Q[0-9]+ \(pointer\)/) { cls = "pointer"; rest = src; sub(/^open: Q[0-9]+ \(pointer\)/, "", rest) }
    else if (src ~ /^open \(queued, none\)$/) { cls = "none"; rest = "" }
    else if (src ~ /^open \(queued, pointer\)/) { cls = "pointer"; rest = src; sub(/^open \(queued, pointer\)/, "", rest) }
    else { say("C1", no, id " has an open line that needs its class: open: Q<n> (pointer|none) or open (queued, pointer|none)"); return }
    if (cls == "pointer") {
      if (rest ~ /^:/) { sub(/^:[ \t]*/, "", rest); cite(rest, no, id) }
      else say("C6", no, id " is an open pointer line that cites no path:line \"<text>\"")
    }
    lkind[id] = "open"; lcls[id] = cls; if (replaced) lrep[id] = 1
    if (src ~ /^open \(queued/ && impact == "2") say("C1", no, id " is open (queued) at impact 2, which is never queued")
    if (!replaced) {
      nopen++; oimpact[nopen] = impact; oat[nopen] = no; oid[nopen] = id; oq[nopen] = ""
      if (src ~ /^open:/) { match(src, /Q[0-9]+/); oq[nopen] = substr(src, RSTART, RLENGTH) }
    }
    return
  }
  if (src ~ /^(asked|delegated)([ \t:,]|$)/) { lkind[id] = "said"; if (src ~ /^(asked|delegated) Q[0-9]+/) { lq[id] = src; sub(/^(asked|delegated) /, "", lq[id]); sub(/[,:].*$/, "", lq[id]) } nsaid++; said[nsaid] = src; saidat[nsaid] = no; saidid[nsaid] = id; return }
  say("C1", no, id " has no source among request, found, asked, delegated and assumed")
}
# a draft waits when its Status is Draft and its last "### Round" holds a Q entry with no "A:" line (3.11); nothing else decides
function waiting(    i, st) {
  st = tolower(status)
  if (!(hasstatus && index(st, "draft") == 1) || !rseq) return 0
  for (i = 1; i <= nent; i++) if (entround[i] == rseq && !entans[i]) return 1
  return 0
}
# a round or a notice ends: what was shown with it must be on record
function close_group() { if (group != "" && !shown) say("C3", groupat, "this " group " has no \"Shown: <ids>\" or \"Shown: none\" line"); group = "" }
# the Q entry being read is complete: its bracket, "[<surface> / <facet>, D<n>(, follow-up to Q<k> | , correction | , building)]", and its text
function close_q(    br, names, text, p, n, f, i, part, nd, d, follow, qid, low, tag, pair, bad) {
  if (!inq) return
  inq = 0; stored = 0; p = qtext; sub(/^- /, "", p)
  qid = p; sub(/[^0-9Q].*$/, "", qid)
  nd = 0; d = ""; names = " "; follow = ""; text = ""; tag = ""; pair = ""; bad = ""
  if (match(p, /^Q[0-9]+[ \t]*\[[^]]*\]:?/)) {
    br = substr(p, 1, RLENGTH); text = trim(substr(p, RLENGTH + 1)); sub(/^[^[]*\[/, "", br); sub(/\]:?$/, "", br)
    n = split(br, f, ",")
    for (i = 1; i <= n; i++) {
      part = trim(f[i])
      if (part ~ /^follow-up to Q[0-9]+$/) { follow = part; sub(/^follow-up to /, "", follow); continue }
      if (part == "correction" || part == "building") { tag = part; continue }
      if (part ~ /^D[0-9]+$/) { nd++; d = part; names = names d " "; continue }
      if (nd == 0 && pair == "") { pair = part; continue }
      bad = part
    }
  }
  if (qid !~ /^Q[0-9]+$/) { rmal[curround] = 1; say("C3", qat, "a question with no id or decision"); return }
  if (qid in qline) say("C7", qat, qid " is used twice")
  if (nd == 0) { rmal[curround] = 1; say("C3", qat, qid " names no decision") }
  else if (nd > 1) { rmal[curround] = 1; say("C3", qat, qid " names more than one decision") }
  else { nq++; qd[nq] = d; qdat[nq] = qat; qdid[nq] = qid; qpair[nq] = pair; if (nent) { entdec[nent] = d; entat[nent] = qat; entid[nent] = qid } }
  if (pair != "" && !where_ok(pair)) say("C3", qat, qid " has a bracket that does not start with its \"<surface> / <facet>\": " pair)
  else if (pair == "") say("C3", qat, qid " has a bracket with no \"<surface> / <facet>\" before its decision: [<surface> / <facet>, D<n>]")
  else if (bad != "") say("C3", qat, qid " has a bracket with something other than its pair, its decision and follow-up to Q<k>, correction or building: " bad)
  n = gsub(/\?/, "?", text)
  if (n != 1) say("C4", qat, qid " has " n " question marks, not one")
  low = tolower(text)
  if (low ~ /all of the above|go with the above|go with these|go with all of them|(accept|use|take) (all )?(the|these|those) (defaults|assumptions|recommendations)|accept all (the )?(defaults|assumptions|recommendations)|accept all of (these|them)|accept (all|these|them all) *\?/)
    say("C4", qat, qid " offers to accept several decisions at once")
  if (follow != "") {
    if (nd == 1 && nent) entfol[nent] = 1
    if (round != "2") say("C5", qat, qid " is a follow-up outside round 2")
    if (!(follow in qline)) say("C5", qat, qid " follows up " follow ", which is not an earlier question")
    else if (qdec[follow] != d) say("C5", qat, qid " follows up " follow ", which asks about another decision")
  } else {
    if (nd == 1 && round != "later") { if (d in asked) say("C3", qat, d " is asked by " asked[d] " and " qid ", and neither is a follow-up"); else asked[d] = qid }
  }
  if (round == "1" || round == "2" || round == "more") {
    if (++inround[curround] == 6) say("C5", qat, "more than five questions in round " round " (" qid " is the sixth); five is the most")
    if (++nstage == 11) say("C5", qat, qid " is an eleventh question in the stage, follow-ups included; ten is the most")
  }
  if (round == "none") say("C5", qat, qid " is under no round")
  if (round == "later" && tag == "") say("C5", qat, qid " is under Later and says neither correction nor building")
  if (tag == "building" && ++nbuilding == 4) say("C5", qat, qid " is a fourth question found while building; three is the most")
  if (!(qid in qline)) { qline[qid] = qat; qdec[qid] = d; qnames[qid] = names; qrnd[qid] = curround }
}
# the A: line of a Q entry: an answer, or one of the fixed forms (3.7)
# a Queue (which 1) or Queue 2 (which 2) line: entries "D<n> (<3|2>, <all|some|one>, <none|pointer>)", comma-separated; Queue: none is empty
function parse_queue(line, which,    t, e, n) {
  t = line; sub(/^Queue( 2)?:[ \t]*/, "", t); sub(/[ \t]+$/, "", t); n = 0
  if (t == "none" && which == 1) { qn[which] = 0; return 1 }
  while (t != "") {
    if (!match(t, /^D[0-9]+ \([32], (all|some|one), (none|pointer)\)/)) { qn[which] = 0; return 0 }
    e = substr(t, 1, RLENGTH); t = substr(t, RLENGTH + 1); n++
    qid[which, n] = e; sub(/ .*/, "", qid[which, n])
    qimp[which, n] = substr(e, index(e, "(") + 1, 1)
    qreach[which, n] = e; sub(/^[^,]*, /, "", qreach[which, n]); sub(/,.*/, "", qreach[which, n])
    qcls[which, n] = e; sub(/^.*, /, "", qcls[which, n]); sub(/\)$/, "", qcls[which, n])
    if (t == "") break
    if (t !~ /^, D/) { qn[which] = 0; return 0 }
    t = substr(t, 3)
  }
  if (n == 0) { qn[which] = 0; return 0 }
  qn[which] = n
  for (e = 1; e <= n; e++) if (!((which, qid[which, e]) in qposn)) qposn[which, qid[which, e]] = e
  return 1
}
function aform(a,    q) {
  q = "\".*[^\" \t].*\""
  sub(/^[ \t]*A:[ \t]*/, "", a); sub(/[ \t]+$/, "", a)
  if (a ~ /^".*[^" \t].*"$/) return 1
  if (a == "(none)") return 1
  if (a ~ ("^\\(reply did not settle it\\):[ \t]*" q "$")) return 1
  if (a ~ ("^\\(correction [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\\):[ \t]*" q "$")) return 1
  if (a ~ ("^\\(delegated\\):[ \t]*" q "$")) return 1
  return 0
}
{ sub(/\r$/, "") }
# a fence would hide whatever stands in it from every check below; an earlier pass is kept as it is, fences and all,
# as long as none of them takes a round, a Later group, a notice or the next section with it
fence != "" && sec == "clar" && round == "pass" && /^(###[ \t]+(Round|Later|Notice)([ \t]|$)|##[ \t])/ { say("C3", NR, "a code fence in an earlier pass hides a heading") }
fence == "" && /^[ \t]*(```|~~~)/ && sec == "list" { say("C1", NR, "a code fence in the decision list hides what is in it") }
fence == "" && /^[ \t]*(```|~~~)/ && sec == "clar" && round != "pass" { say("C3", NR, "a code fence in the clarifications hides what is in it") }
fence != "" { if (index($0, fence) == 1) { rest = substr($0, length(fence) + 1); gsub(substr(fence, 1, 1), "", rest); if (trim(rest) == "") fence = "" } next }
/^(```|~~~)/ { close_q(); match($0, /^(`+|~+)/); fence = substr($0, 1, RLENGTH); next }
NR <= 30 && !hasstatus && /^\*\*Status:\*\*/ { status = $0; sub(/^\*\*Status:\*\*/, "", status); status = trim(status); statusat = NR; hasstatus = 1 }
/^## / {
  close_q(); close_group(); sec = ""; inans = 0
  if ($0 ~ /^## Contract decisions[ \t]*$/) { sec = "list"; listat = NR }
  else if ($0 ~ /^## Clarifications[ \t]*$/) { sec = "clar"; round = "none"; hasclar = 1; clarat = NR; pastheading = 0; curround = 0 }
  else if (tolower($0) ~ /^## +clarification/) say("C3", NR, "questions are read only under a heading that is exactly \"## Clarifications\"")
  next
}
sec == "list" && /^[ \t]*\|/ { row($0, NR); next }
sec == "list" && /^No contract decision:[ \t]*[^ \t]/ { reason = 1; next }
sec == "list" && /^---+[ \t]*$/ { next }
sec == "list" && /[^ \t]/ { say("C1", NR, "only table rows and the \"No contract decision:\" line belong in the decision list: every decision is a row that starts with a pipe"); next }
# the lines a round reply opened (3.4): "Opened: D<n>, D<m>", under the round, after its A: lines
sec == "clar" && round != "pass" && /^Opened:/ {
  close_q(); inans = 0
  if (!curround) { say("C3", NR, "an Opened line stands under a round, after its A: lines"); next }
  opl_n++; opl_at[opl_n] = NR; opl_seq[opl_n] = curround
  t = $0; sub(/^Opened:[ \t]*/, "", t); sub(/[ \t]+$/, "", t)
  if (t !~ /^D[0-9]+(, D[0-9]+)*$/) { say("C3", NR, "an Opened line not in its form: Opened: D<n>, D<m>"); next }
  n = split(t, oa, /, /)
  for (i = 1; i <= n; i++) if (!(oa[i] in openedat)) { openedat[oa[i]] = NR; oseq[oa[i]] = curround; opened[++nopened] = oa[i] }
  next
}
# a cap the person put on the number of questions (3.5): "Limit: <n>, "<their words>"". The quoted words are no question.
# Legal places: first under the heading, above Queue:, or under the round whose reply gave it. A pass is kept as it is.
sec == "clar" && round != "pass" && /^Limit:/ {
  close_q(); inans = 0
  if ($0 !~ /^Limit:[ \t]*[0-9]+,[ \t]*"[^"]*[^" \t][^"]*"[ \t]*$/) { say("C9", NR, "a limit not written as \"Limit: <n>, \"<their words>\"\""); next }
  nlim++; limn[nlim] = $0; sub(/^Limit:[ \t]*/, "", limn[nlim]); limn[nlim] += 0; limat[nlim] = NR; limseq[nlim] = curround; limok[nlim] = 1
  if (!pastheading) {
    if (hasq) { limok[nlim] = 0; say("C9", NR, "a Limit line between Queue: and the first ### Round: the limit stands first under ## Clarifications, above Queue:, or under the round whose reply gave it") }
    else if (topother) { limok[nlim] = 0; say("C9", NR, "a Limit line that is not first under ## Clarifications: it stands first, above Queue:, or under the round whose reply gave it") }
  } else if (!curround) { limok[nlim] = 0; say("C9", NR, "a Limit line in no legal place under " (round == "later" ? "### Later" : round == "notice" ? "### Notice" : "a heading that is no round") ": first under ## Clarifications, above Queue:, or under the round whose reply gave it") }
  next
}
# the queue (3.4): one line under ## Clarifications, before any heading; round 2 writes Queue 2 under its own heading, before its questions
sec == "clar" && round != "pass" && /^Queue 2:/ {
  close_q(); inans = 0
  if (!(curround && round == "2" && curround == seqof["2"]) || nroundq[curround]) say("C3", NR, "the Queue 2 line stands under ### Round 2, before its questions")
  else if (hasq2) say("C3", NR, "a second Queue 2 line")
  else if (!parse_queue($0, 2)) { q2seen = 1; say("C3", NR, "a Queue 2 line not in its form: Queue 2: D<n> (<3|2>, <all|some|one>, <none|pointer>), ...") }
  else { hasq2 = 1; q2seen = 1; q2at = NR }
  next
}
sec == "clar" && round != "pass" && /^Queue:/ {
  close_q(); inans = 0
  if (pastheading) say("C3", NR, "the Queue line stands under ## Clarifications, before any heading, and is never rewritten")
  else if (hasq) say("C3", NR, "a second Queue line: the queue is one line and is never rewritten")
  else { hasq = 1; qat1 = NR; qform1 = parse_queue($0, 1); if (!qform1) say("C3", NR, "a Queue line not in its form: Queue: none, or D<n> (<3|2>, <all|some|one>, <none|pointer>), ...") }
  next
}
sec == "clar" && /^###[ \t]+(\*\*|__)?Q[0-9]+/ { close_q(); inans = 0; rmal[curround] = 1; say("C3", NR, "a question not written as \"- Q<n> [...]: ...\""); next }
sec == "clar" && /^### / {
  close_q(); close_group(); inans = 0; pastheading = 1
  curent = 0; curround = 0
  if ($0 ~ /^### Round /) {
    round = $3; nrounds++; group = "round"; groupat = NR; shown = 0; rseq++; curround = rseq; rat[rseq] = NR
    if ($0 !~ /^### Round [0-9]+ \([^()]*[^() \t][^()]*\)[ \t]*$/) say("C3", NR, "a Clarifications heading not in the form of the spec: ### Round <n> (<date>)")
    if (round != "1" && round != "2") { round = "more"; say("C5", NR, "a third round; two is the most") }
    else if (round in stood) say("C5", NR, "round " round " stands twice; there are two rounds, each once")
    stood[round] = 1; rname[rseq] = round; if (!(round in seqof)) seqof[round] = rseq
  } else if ($0 ~ /^### Later([ \t]|$)/) {
    round = "later"; nlater++
    if ($0 !~ /^### Later \([^()]*[^() \t][^()]*\)[ \t]*$/) say("C3", NR, "a Clarifications heading not in the form of the spec: ### Later (<date>)")
  } else if ($0 ~ /^### Notice([ \t]|$)/) {
    round = "notice"; group = "notice"; groupat = NR; shown = 0
    if ($0 !~ /^### Notice \([^()]*[^() \t][^()]*\)[ \t]*$/) say("C3", NR, "a Clarifications heading not in the form of the spec: ### Notice (<date>)")
  } else if ($0 ~ /^### Pass([ \t]|$)/) { round = "pass"; npass++; if (!nrounds) earlier = 1; if (nrounds) say("C5", NR, "an earlier-shape pass stands above the rounds, not after one") }
  else { round = "none"; say("C3", NR, "a Clarifications heading not in the form of the spec: ### Round <n> (<date>), ### Later (<date>), ### Notice (<date>) or ### Pass") }
  next
}
sec == "clar" && round != "pass" {
  if ($0 ~ /^- Q/) {
    close_q(); inans = 0; inq = 1; qtext = $0; qat = NR
    nent++; curent = nent; entround[nent] = curround; entans[nent] = 0; if (curround) nroundq[curround]++
    if (round == "notice") say("C3", NR, "a notice asks nothing")
    next
  }
  if ($0 ~ /^Shown:/) {
    close_q(); inans = 0; curent = 0
    if (group == "") { say("C3", NR, "a Shown line belongs to a round or a notice"); next }
    shown = 1; list = trim(substr($0, 7))
    if (list == "none") next
    if (list !~ /^D[0-9]+([ \t]*,[ \t]*D[0-9]+)*$/) { say("C3", NR, "Shown names decision ids or \"none\""); next }
    n = split(list, ids, /[ \t]*,[ \t]*/); for (i = 1; i <= n; i++) { nshown++; sid[nshown] = ids[i]; sidat[nshown] = NR }
    next
  }
  if ($0 ~ /^[ \t]*$/) { close_q(); next }
  if (!pastheading) topother = 1
  # what was sent with a question is kept as sent
  if (inq && $0 ~ /^[ \t]/ && $0 !~ /^[ \t]*A:/ && (stored || $0 ~ /^[ \t]+(Why:|[a-d]\))/) && $0 ~ /^[ \t]*((Why:|[a-d]\)|>|#+|\*+|_+|\()[ \t]*)*Q[0-9]+((\*\*|__)?[ \t]?[[(]|:)/) { say("C3", NR, "a question on a stored line"); stored = 1; next }
  if (inq && $0 ~ /^[ \t]+(Why:|[a-d]\))/) { stored = 1; next }
  if (inq && stored && $0 ~ /^[ \t]/ && $0 !~ /^[ \t]*(A:|[-*+][ \t]|[0-9]+[.)][ \t]|(\*\*|__)?Q[0-9]+(\*\*|__)?[ \t]*\[)/) { next }
  if ($0 ~ /^[ \t]*([-*+]|[0-9]+[.)])?[ \t]*(\*\*|__)?Q[0-9]+(\*\*|__)?[ \t]*\[/) { close_q(); inans = 0; rmal[curround] = 1; say("C3", NR, "a question not written as \"- Q<n> [...]: ...\""); next }
  if ($0 ~ /^[ \t]*A:/) {
    close_q(); inans = 1
    if (curent) { entans[curent] = 1; if ($0 ~ /^[ \t]*A:[ \t]*\(none\)[ \t]*$/) entnone[curent] = 1 }
    if (!aform($0)) say("C3", NR, "an \"A:\" line in none of the fixed forms: an answer in quotation marks, (none), (reply did not settle it), (correction <date>), (delegated)")
    next
  }
  if ($0 ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/ && !inans) { close_q(); say("C3", NR, "a bullet that is neither a question nor its options"); next }
  if ($0 ~ /^[ \t]/ && inq) { qtext = qtext " " trim($0); next }
  if ($0 ~ /^[ \t]/ && inans) next
  close_q(); inans = 0
  if ($0 ~ /Q[0-9]+/) say("C3", NR, "a line names a question outside any accepted form")
  else if (index($0, "?")) say("C4", NR, "a question mark in text that belongs to no question or reply")
}
# how many questions a round may hold: five, the rest of its queue, and what the limit of the person leaves after the questions sent before it
function roomn(seq, which,    m, room, r) {
  m = which ? qn[which] : 0; r = 5
  if (which == 2) { m = 0; for (room = 1; room <= qn[2]; room++) if (qimp[2, room] == "3") m++ }
  if (m < r) r = m
  for (room = nv; room >= 1; room--) if (vseq[room] < seq) { room = vn[room] - sentbefore[seq]; if (room < 0) room = 0; if (room < r) r = room; break }
  return r
}
# the lines a round asks, each once, in the order they stand: rs_n, rs_d[]
function roundset(seq, drop2,    i, d, seen) {
  rs_n = 0; split("", seen)
  for (i = 1; i <= nent; i++) if (entround[i] == seq && entdec[i] != "" && (entdec[i] in dline) && !(entdec[i] in seen)) {
    d = entdec[i]; seen[d] = 1
    if (drop2 && dimp[d] == "2") continue
    rs_d[++rs_n] = d
  }
}
function keyrank(imp, reach, cls) { return (imp == "3" ? 0 : 1) * 100 + (reach == "all" ? 0 : (reach == "some" ? 1 : 2)) * 10 + (cls == "none" ? 0 : 1) }
# the checks of C9 on a queue (which 1 or 2): its entries against their lines, its order, and what is missing
function qentries(which, name,    i, id, at, rk, prev, prevrk, prevat) {
  at = (which == 1) ? qat1 : q2at; prev = ""
  for (i = 1; i <= qn[which]; i++) {
    id = qid[which, i]
    if (!(id in dline)) { say("C9", at, name " entry " id ": no such line in the decision list"); continue }
    if (qposn[which, id] != i) { say("C9", at, id " is named twice in " name); continue }
    if (qimp[which, i] != dimp[id]) say("C9", at, name " entry " id " has impact " qimp[which, i] ", and its line has impact " dimp[id])
    if (which == 2 && qimp[which, i] != "3") say("C9", at, name " entry " id " is impact 2; Queue 2 holds impact-3 lines only")
    if ((id in lcls) && lcls[id] != "" && qcls[which, i] != lcls[id]) say("C9", at, name " entry " id " has class " qcls[which, i] ", and its line reads " lcls[id])
    if (lkind[id] == "request" || lkind[id] == "found") say("C9", at, id " is known (" lkind[id] ") and is not in the queue")
    if (qimp[which, i] == "2" && qcls[which, i] == "pointer") say("C9", at, name " entry " id " is an impact-2 pointer line, which is never in the queue")
    rk = keyrank(qimp[which, i], qreach[which, i], qcls[which, i])
    if (prev != "" && (prevrk > rk || (prevrk == rk && (prev in dline) && dline[prev] > dline[id]))) say("C9", at, name " entry " id " comes after " prev " out of order: the order is impact, reach, class, then line number")
    prev = id; prevrk = rk
  }
}
# does the line belong in the queue by what its source says: not known, and may be asked (3.4)
function belongs(id) {
  if (id in lrep || (id in inlater) || (id in openedat)) return 0
  if (lkind[id] == "assumed" && lbasis[id] ~ /^out of scope until D[0-9]+ is built$/) return 0
  if (lkind[id] != "open" && lkind[id] != "assumed") return 0
  return (dimp[id] == "3" || (dimp[id] == "2" && lcls[id] == "none"))
}
function qrule(    i, t, e, cum, has, rb, id, nexp, k, d, p, which, nm, s1, r1asked, wp, after, ln) {
  split("", inlater); for (i = 1; i <= nent; i++) if (entround[i] == 0 && entdec[i] != "") inlater[entdec[i]] = 1
  # the limit of the person counts what was sent after it stood: the questions already sent count toward it
  # each limit binds its own rounds: from the round it is recorded under to the round the next one is recorded under
  # (the last, to the end), the questions sent in all, the ones already sent included, may not exceed its n
  for (k = 1; k <= nv; k++) {
    e = (k < nv) ? vseq[k + 1] : rseq; after = 0; cum = 0
    for (t = 1; t <= rseq; t++) { if (t <= e) cum += nq_in[t]; if (t > vseq[k] && t <= e) after += nq_in[t] }
    if (after > 0 && cum > vn[k]) say("C9", vat[k], "more questions than the limit allows: " vn[k] " at most, " cum " sent" (k < nv ? " before the next limit" : ""))
  }
  # round 2 holds no impact-2 line (C5)
  for (i = 1; i <= nent; i++) if (entround[i] > 0 && rname[entround[i]] == "2" && entdec[i] in dline && dimp[entdec[i]] == "2") say("C5", entat[i], entid[i] " asks " entdec[i] ", an impact-2 line, in round 2; round 2 holds no impact-2 line")
  # an Opened: line stands under a round whose reply was recorded
  for (i = 1; i <= opl_n; i++) { has = 0; for (k = 1; k <= nent; k++) if (entround[k] == opl_seq[i] && entans[k]) has = 1; if (!has) say("C3", opl_at[i], "an Opened line under a round that has no reply: it is recorded after the A: lines of the reply") }
  # a line an answer opened is on Queue 2, when a round 2 follows the round that opened it; and not on Queue:, and is impact 3
  for (i = 1; i <= nopened; i++) {
    id = opened[i]
    if (!(id in dline)) { say("C3", openedat[id], "Opened names " id ", which is not in the list"); continue }
    if (hasq && qform1 && ((1, id) in qposn)) say("C9", openedat[id], id " is named on an Opened: line and is also on Queue:")
    if (dimp[id] != "3") say("C9", openedat[id], id " is named on an Opened: line and is not impact 3")
    else if (seqof["2"] > oseq[id] && !(hasq2 && ((2, id) in qposn))) say("C9", openedat[id], id " is named on an Opened: line and is missing from Queue 2")
  }
  # the queue line: required under a Clarifications that has a round; a pass-only section is exempt; the rest have an empty queue
  if (hasclar && nrounds > 0 && !hasq) { say("C9", clarat, "no Queue: line under ## Clarifications, which has a ### Round"); return }
  if (hasclar && nrounds == 0 && !hasq && npass) return
  if (hasq && !qform1) return
  if (hasq) qentries(1, "Queue")
  wp = 0
  for (i = 1; i <= ndl; i++) {
    id = dorder[i]
    if (lkind[id] == "assumed" && lbasis[id] ~ /^out of scope until D[0-9]+ is built$/ && !(id in lrep)) wp = 1
    if (!belongs(id) || (hasq && ((1, id) in qposn))) continue
    if (hasq && qn[1] == 0) say("C9", qat1, "Queue: none, but " id " belongs in the queue")
    else say("C9", dline[id], id " belongs in the queue and is missing from " (hasq ? "the Queue: line" : "it: there is no Queue: line, which is an empty queue"))
  }
  if (wp && hasq && qn[1] > 1) say("C9", qat1, "a which-part queue (3.5) holds one line, its only entry; this queue holds " qn[1])
  # a round questions are the first n of its queue
  for (which = 1; which <= 2; which++) {
    t = seqof[which ""]; if (!t) continue
    nm = (which == 1) ? "Queue" : "Queue 2"
    if (which == 1 && !hasq) continue
    if (which == 2) { if (!hasq2) { if (!q2seen) say("C9", rat[t], "round 2 has no Queue 2 line"); continue }; qentries(2, "Queue 2") }
    rb = rmal[t]; for (i = 1; i <= nent; i++) if (entround[i] == t && (entdec[i] == "" || !(entdec[i] in dline))) rb = 1
    if (rb) continue
    nexp = roomn(t, which); roundset(t, which == 2); k = rs_n
    for (i = 1; i <= k; i++) { d = rs_d[i]; p = (((which, d) in qposn) ? qposn[which, d] : 0); if (p == 0 || p > k) say("C9", rat[t], "round " which " asks " d ", which is not among the first " k " of " nm ", the prefix of its questions") }
    if (k < nexp) say("C9", rat[t], "round " which " asks " k " lines; the first " nexp " of " nm " are its prefix")
  }
  # Queue 2: the unasked impact-3 entries, and the unsettled ones
  if (hasq && hasq2 && seqof["2"]) {
    s1 = seqof["1"]; split("", r1asked)
    for (i = 1; i <= nent; i++) if (s1 && entround[i] == s1 && entdec[i] != "") r1asked[entdec[i]] = 1
    for (i = 1; i <= qn[1]; i++) {
      id = qid[1, i]
      if (!(id in dline) || (id in lrep) || qimp[1, i] != "3" || (id in r1asked) || ((2, id) in qposn)) continue
      if (lkind[id] == "assumed" && lbasis[id] ~ /^out of scope until D[0-9]+ is built$/) continue
      say("C9", q2at, "Queue 2 is missing " id ", an impact-3 line round 1 did not ask")
    }
    split("", laterasked); for (i = 1; i <= nent; i++) if (entround[i] > 0 && entround[i] != s1 && entdec[i] != "") laterasked[entdec[i]] = 1
    for (i = 1; i <= qn[2]; i++) {
      id = qid[2, i]
      if (!(id in dline) || (id in lrep) || (id in openedat)) continue
      if (((1, id) in qposn) && !(id in r1asked)) continue
      if (((1, id) in qposn) && lkind[id] != "assumed" && lkind[id] != "request" && lkind[id] != "found" && !(lkind[id] == "said" && !(id in laterasked))) continue
      say("C9", q2at, "Queue 2 entry " id " is not owed: Queue 2 holds only the unasked impact-3 entries of Queue:, the unsettled ones and the opened ones")
    }
    for (i = 1; i <= nent; i++) if (s1 && entround[i] == s1 && entnone[i] && entdec[i] != "") {
      id = entdec[i]
      if (((1, id) in qposn) && qcls[1, qposn[1, id]] == "none" && lkind[id] == "open" && !((2, id) in qposn)) say("C9", q2at, "Queue 2 is missing " id ", which a round-1 question left unanswered and which is owed a follow-up")
    }
  }
  # inside the prefix of a waiting round no line is written assumed
  if (wq && hasq && (wq == 1 || hasq2)) {
    nexp = roomn(wseq, wq)
    for (i = 1; i <= nexp && i <= qn[wq]; i++) { id = qid[wq, i]; if ((id in dline) && lkind[id] == "assumed" && !(id in lrep) && !(id in c6flag)) say("C9", dline[id], id " is inside the prefix of the waiting round " wq " and is written assumed: a line asked is not assumed") }
  }
}
END {
  close_q(); close_group()
  if (fence != "") exit 3
  if (only == "waiting") { print (waiting() ? "waiting" : "not-waiting"); exit 0 }
  status_low = tolower(status); draft = (hasstatus && index(status_low, "draft") == 1)
  if (!listat) say("C1", 1, "no \"## Contract decisions\" section")
  else if (!rows && !reason) say("C1", listat, "an empty decision list with no \"No contract decision: <reason>\" line")
  for (i = 1; i <= nsaid; i++) {
    s = said[i]; id = saidid[i]
    if (s ~ /^asked, earlier pass:[ \t]*"[^"]*[^" \t][^"]*"/) { if (!earlier) say("C2", saidat[i], id " cites an earlier pass, and none stands before the first round"); continue }
    if (s ~ /^delegated, (request|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]):[ \t]*"[^"]*[^" \t][^"]*"/) continue
    if (s ~ /^asked, correction [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]:[ \t]*"[^"]*[^" \t][^"]*"/) continue
    if (s !~ /^(asked|delegated) Q[0-9]+(, relayed by [^:]+)?:[ \t]*"[^"]*[^" \t][^"]*"/) { say("C2", saidat[i], id " needs a question id and the words in quotation marks: " s); continue }
    q = s; sub(/^[a-z]+ /, "", q); sub(/[,:].*$/, "", q)
    if (!(q in qline)) say("C2", saidat[i], id " cites " q ", and there is no such question")
    else if (!index(qnames[q], " " id " ")) say("C2", saidat[i], id " cites " q ", which does not ask about it")
  }
  for (i = 1; i <= nq; i++) if (!(qd[i] in dline)) say("C3", qdat[i], qdid[i] " names " qd[i] ", which is not in the list")
  # a question carries the same pair as its line, in the same order
  for (i = 1; i <= nq; i++) if ((qd[i] in lwhere) && qpair[i] != "" && where_ok(qpair[i]) && (wsurf " / " wfacet) != lwhere[qd[i]]) say("C10", qdat[i], qdid[i] " carries the pair \"" qpair[i] "\", which differs from the pair \"" lwhere[qd[i]] "\" of " qd[i])
  for (i = 1; i <= nshown; i++) if (!(sid[i] in dline)) say("C3", sidat[i], "Shown names " sid[i] ", which is not in the list")
  for (i = 1; i <= nrep; i++) if (!(repto[i] in dline) || repto[i] == repfrom[i]) say("C7", repat[i], repfrom[i] " is replaced by " repto[i] ", which names no other line")
  for (i = 1; i <= nrep; i++) next_of[repfrom[i]] = repto[i]
  for (i = 1; i <= nrep; i++) {
    if (repto[i] == repfrom[i]) continue
    cur = repfrom[i]; for (steps = 0; (cur in next_of) && steps <= nrep; steps++) cur = next_of[cur]
    if (cur in next_of) say("C7", repat[i], repfrom[i] " is replaced in a circle, so no line stands")
  }
  for (i = 1; i <= nopen; i++) {
    if (oq[i] != "" && !(oq[i] in qline)) say("C2", oat[i], oid[i] " is open on " oq[i] ", and there is no such question")
    else if (oq[i] != "" && !index(qnames[oq[i]], " " oid[i] " ")) say("C2", oat[i], oid[i] " is open on " oq[i] ", which does not ask about it")
    if (oimpact[i] == "1") say("C1", oat[i], oid[i] " is open at impact 1, which is never a question")
    else if (oimpact[i] == "2" && !draft) say("C1", oat[i], oid[i] " is open and the Status is not Draft")
    else if (oimpact[i] == "3" && !draft) say("C8", oat[i], oid[i] " is open at impact 3 and the Status is not Draft")
  }
  if (index(status_low, "assumed") == 1 && mode != "autonomous") say("C8", statusat, "Status " status " needs the mode autonomous; the mode given is " (mode == "" ? "none" : mode))
  # the limit (3.5): with more than one Limit line the last in file order binds, from the round it is recorded under
  # what each round holds: its questions, the lines they ask, and how many were sent before it
  for (t = 1; t <= rseq; t++) { nq_in[t] = 0; sentbefore[t] = 0 }
  for (i = 1; i <= nent; i++) if (entround[i] > 0) nq_in[entround[i]]++
  tot = 0; for (t = 1; t <= rseq; t++) { sentbefore[t] = tot; tot += nq_in[t] }
  totalsent = tot
  # a limit under a round binds only if that round had a reply
  for (k = 1; k <= nlim; k++) if (limseq[k] > 0 && limok[k]) {
    has = 0; for (i = 1; i <= nent; i++) if (entround[i] == limseq[k] && entans[i]) has = 1
    if (!has) { limok[k] = 0; say("C9", limat[k], "a Limit line recorded under a round that has no reply: it is recorded under the round whose reply gave it"); }
  }
  nv = 0; for (k = 1; k <= nlim; k++) if (limok[k]) { nv++; vn[nv] = limn[k]; vseq[nv] = limseq[k]; vat[nv] = limat[k] }
  uselim = (nv > 0); if (uselim) L = vn[nv]
  # C6: while a round waits, a pointer is never known and a decision of impact 3 is asked: an assumed line of impact 3 is out of scope,
  # settled as 3.8 and 3.9 say (reply did not settle it, earlier reply not in view), or beyond the limit of the person: past the prefix of the
  # waiting round, once the questions sent have reached the limit (3.5).
  wseq = 0; wq = 0
  if (waiting()) {
    wseq = rseq; wq = (rname[wseq] == "1") ? 1 : ((rname[wseq] == "2") ? 2 : 0)
    wn = roomn(wseq, wq)
    # a settled basis counts only for a line a Q of a round other than the waiting one names
    for (i = 1; i <= nent; i++) if (entround[i] > 0 && entround[i] != rseq && entdec[i] != "") askedearlier[entdec[i]] = 1
    reached = (uselim && totalsent >= L)
    for (i = 1; i <= nasm; i++) {
      id = asmid[i]
      if (asmimp[i] != "3" || asmbasis[i] ~ /^out of scope until D[0-9]+ is built$/) continue
      if ((asmbasis[i] ~ /^reply did not settle it(:|$)/ || asmbasis[i] ~ /^earlier reply not in view$/) && (id in askedearlier)) continue
      if (reached && (!wq || !((wq, id) in qposn) || qposn[wq, id] > wn)) continue
      say("C6", asmat[i], id " is an impact-3 line assumed while a round waits: a pointer is never known, and it is asked, settled, out of scope or beyond the limit"); c6flag[id] = 1
    }
  }
  # C9: the queue (3.4) and the limit (3.5)
  qrule()
  exit found ? 1 : (unlooked ? 4 : 0)
}' "$spec"
rc=$?
case "$rc" in 0 | 1) exit "$rc" ;; 4) exit 2 ;; 3) echo "could-not-look: a code fence in $spec is never closed" >&2; exit 2 ;; *) echo "could-not-look: awk failed on $spec" >&2; exit 2 ;; esac
