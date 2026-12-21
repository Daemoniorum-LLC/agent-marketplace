# word tokenizer for command-intent.sh. Loaded together with
# command-intent-rules.awk (awk -f this -f that); the header there says what
# the pair prints. This half splits one command text into simple commands and
# their DEQUOTED words, and hands each finished simple command to
# process_cmd() in the rules file.
#
# It is a conservative reader, not a shell parser. Where it cannot follow the
# text it sets SOFT (pattern-dependent ambiguity) and stops; it never guesses.
# Nothing here recurses: code found inside the text ($(...), a `bash -c`
# argument, a heredoc into a shell) is put on a queue with its depth and read
# by the same loop later.
#
# Per-word state: WV value, WQ "had a quote or backslash", WD "has a live
# expansion", ALT/ALTS what the word can expand to (command-intent-expand.awk),
# WP whether it is a process substitution whose output could be read. Per-command state: NW words, SIN_KIND/SIN_TEXT for a heredoc,
# herestring or `<` redirect, PIPE_KIND/PIPE_TEXT for what the previous
# command in the pipeline produces.

function enqueue(text, depth) {
  if (depth > 4) { HARD = "it nests interpreters or substitutions deeper than 4 levels"; return }
  QN++; QT[QN] = text; QD[QN] = depth
}

function dq_close(s, i, n,   c) {
  while (i <= n) {
    c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == "\"") return i
    i++
  }
  return 0
}

# Index of the ")" that closes a "$(" whose body starts at i, or 0.
function paren_close(s, i, n,   d, c, j) {
  d = 1
  while (i <= n) {
    c = substr(s, i, 1)
    if (c == "\\") { i += 2; continue }
    if (c == SQ) { j = index(substr(s, i + 1), SQ); if (!j) return 0; i += j + 1; continue }
    if (c == "\"") { i = dq_close(s, i + 1, n); if (!i) return 0; i++; continue }
    if (c == "(") d++
    else if (c == ")" && --d == 0) return i
    i++
  }
  return 0
}

# A substitution body: queued as code, and left in the word as a marker so
# expand_word() can also try the word with the body's OUTPUT in its place.
# proc = 1 for <(...) and >(...), whose output is a file the word names.
function add_subst(body, depth, proc) {
  enqueue(body, depth + 1)
  literal_output(body)
  SUBT[++SN] = LO_OK ? LO_TEXT : ""
  WCUR = WCUR B5 SN B6; WDYN = 1; INW = 1
  if (proc) { WPK = LO_OK ? "ok" : "unk"; WPTXT = LO_TEXT }
}

# S[I] is the "(" of "$(", "<(" or ">(".
function take_subst(depth, proc,   e) {
  e = paren_close(S, I + 1, N)
  if (!e) { SOFT = 1; I = N + 1; return }
  add_subst(substr(S, I + 1, e - I - 1), depth, proc)
  I = e + 1
}

function take_backtick(depth,   j) {
  j = I + 1
  while (j <= N && substr(S, j, 1) != "`") j += (substr(S, j, 1) == "\\") ? 2 : 1
  if (j > N) { SOFT = 1; I = N + 1; return }
  add_subst(substr(S, I + 1, j - I - 1), depth, 0)
  I = j + 1
}

# S[I] is "$" (not "$(" and not "$'"). Kept literally; marks the word dynamic.
function take_param(   j, d, c) {
  INW = 1
  if (substr(S, I + 1, 1) == "{") {
    d = 0
    for (j = I + 1; j <= N; j++) {
      c = substr(S, j, 1)
      if (c == "\\") { j++; continue }
      if (c == "{") d++
      else if (c == "}" && --d == 0) break
    }
    if (j > N) { SOFT = 1; I = N + 1; return }
    WCUR = WCUR substr(S, I, j - I + 1); WDYN = 1; I = j + 1
    return
  }
  if (match(substr(S, I + 1, 64), /^([A-Za-z_][A-Za-z0-9_]*|[0-9@*#?!$-])/)) {
    WCUR = WCUR substr(S, I, RLENGTH + 1); WDYN = 1; I += RLENGTH + 1
    return
  }
  WCUR = WCUR "$"; I++
}

function take_dq(depth,   c, x) {
  WQUO = 1; INW = 1; I++
  while (I <= N) {
    c = substr(S, I, 1)
    if (c == "\"") { I++; return }
    if (c == "\\") {
      x = substr(S, I + 1, 1)
      if (x == "\n") { I += 2; continue }
      WCUR = WCUR ((x == "$" || x == "`" || x == "\"" || x == "\\") ? x : "\\" x)
      I += 2
      continue
    }
    if (c == "`") { take_backtick(depth); continue }
    if (c == "$" && substr(S, I + 1, 1) == "(") { I++; take_subst(depth, 0); continue }
    if (c == "$") { take_param(); continue }
    WCUR = WCUR c; I++
  }
  SOFT = 1
}

function take_sq(   j) {
  j = index(substr(S, I + 1), SQ)
  if (!j) { SOFT = 1; I = N + 1; return }
  WCUR = WCUR substr(S, I + 1, j - 1); WQUO = 1; INW = 1; I += j + 1
}

# $'...' — ANSI-C quoting, where \' does not close the string. Every escape
# is decoded (\x65, \145, \u0065 ...): the word that runs is the decoded one.
function take_ansi(   j) {
  WQUO = 1; INW = 1
  for (j = I + 2; j <= N && substr(S, j, 1) != SQ; j++) if (substr(S, j, 1) == "\\") j++
  if (j > N) { SOFT = 1; I = N + 1; return }
  WCUR = WCUR esc_decode(substr(S, I + 2, j - I - 2)); I = j + 1
}

# S[I..] is "<<" (not "<<<"). Cuts the body out of S so the main loop never
# reads it as commands, and records it as this command's stdin. Stacked
# heredocs work because each one finds its body after the same newline.
function take_heredoc(   k, dash, quoted, delim, c, nl, pos, rest, le, line, body, found) {
  k = I + 2
  if (substr(S, k, 1) == "-") { dash = 1; k++ }
  while (substr(S, k, 1) ~ /[ \t]/) k++
  delim = ""
  while (k <= N) {
    c = substr(S, k, 1)
    if (c == SQ || c == "\"" || c == "\\") { quoted = 1; k++; continue }
    if (c !~ /[A-Za-z0-9_.-]/) break
    delim = delim c; k++
  }
  # The body starts after the LOGICAL line: a backslash-newline continues it.
  nl = index(substr(S, k), "\n")
  while (nl > 1 && substr(S, k + nl - 2, 1) == "\\") {
    le = index(substr(S, k + nl), "\n")
    nl = le ? nl + le : 0
  }
  if (delim == "" || !nl) { SOFT = 1; I = N + 1; return }
  pos = k + nl
  while (pos <= N + 1) {
    rest = substr(S, pos)
    le = index(rest, "\n")
    line = le ? substr(rest, 1, le - 1) : rest
    if (dash) sub(/^\t+/, "", line)
    if (line == delim) { found = 1; break }
    if (!le) break
    pos += le
  }
  if (!found) { SOFT = 1; I = N + 1; return }
  body = substr(S, k + nl, pos - (k + nl))
  SIN_TEXT = body
  SIN_KIND = (quoted || (index(body, "$") == 0 && index(body, "`") == 0)) ? "text" : "dyn"
  S = substr(S, 1, k + nl - 1) (le ? substr(S, pos + le) : "")
  N = length(S); I = k
}

function end_word() {
  if (!INW) return
  if (NEXT_IS == "herestr") { SIN_TEXT = plain(WCUR); SIN_KIND = WDYN ? "dyn" : "text" }
  else if (NEXT_IS == "infile") {
    # `< <(echo x)` is readable when the body is a literal; a plain file is not code we read.
    SIN_KIND = (WPK == "ok") ? "text" : (WPK == "unk") ? "unk" : "file"; SIN_TEXT = WPTXT
  }
  else if (NEXT_IS == "fdin") SIN_KIND = "unk"
  else if (NEXT_IS == "") {
    NW++; WQ[NW] = WQUO; WD[NW] = WDYN; WP[NW] = WPK; WPT[NW] = WPTXT
    expand_word(WCUR)
  }
  NEXT_IS = ""; WCUR = ""; WQUO = 0; WDYN = 0; INW = 0; WPK = ""; WPTXT = ""
}

function end_cmd(piped, depth) {
  end_word()
  PROD_KIND = "unk"; PROD_TEXT = ""
  if (NW > 0) process_cmd(depth)
  PIPE_KIND = piped ? PROD_KIND : ""; PIPE_TEXT = PROD_TEXT
  NW = 0; SIN_KIND = ""; SIN_TEXT = ""; NEXT_IS = ""
}

# S[I] is "<" or ">" outside quotes: a redirect, heredoc or herestring.
function take_redirect(c) {
  if (INW && !WQUO && WCUR ~ /^[0-9]+$/) { WCUR = ""; INW = 0 }
  end_word()
  if (substr(S, I, 3) == "<<<") { NEXT_IS = "herestr"; I += 3; return }
  if (substr(S, I, 2) == "<<") { take_heredoc(); return }
  NEXT_IS = (c == "<") ? "infile" : "redir"
  if (substr(S, I, 2) == "<&") NEXT_IS = "fdin"   # stdin from another fd: not traceable
  I++
  while (substr(S, I, 1) ~ /[<>&|]/) I++
}

function tokenize(text, depth,   c, c2) {
  S = text; N = length(S); I = 1
  NW = 0; INW = 0; WCUR = ""; WQUO = 0; WDYN = 0; WPK = ""; WPTXT = ""
  NEXT_IS = ""; SIN_KIND = ""; SIN_TEXT = ""; PIPE_KIND = ""; PIPE_TEXT = ""
  while (I <= N && !SOFT) {
    c = substr(S, I, 1); c2 = substr(S, I, 2)
    if (c == "\\") {
      if (substr(S, I + 1, 1) != "\n") { WCUR = WCUR substr(S, I + 1, 1); WQUO = 1; INW = 1 }
      I += 2
    }
    else if (c == " " || c == "\t") { end_word(); I++ }
    else if (c == "#" && !INW) { while (I <= N && substr(S, I, 1) != "\n") I++ }
    else if (c == SQ) take_sq()
    else if (c == "\"") take_dq(depth)
    else if (c2 == "$" SQ) take_ansi()
    else if (c2 == "$(" || c2 == "<(" || c2 == ">(") { I++; take_subst(depth, c != "$") }
    else if (c == "`") take_backtick(depth)
    else if (c == "$") take_param()
    else if (c == "<" || c == ">" || c2 == "&>") { if (c == "&") I++; take_redirect(substr(S, I, 1)) }
    else if (c2 == "|&") { end_cmd(1, depth); I += 2 }
    else if (c2 == "||" || c2 == "&&" || c2 == ";;") { end_cmd(0, depth); I += 2 }
    else if (c == "|") { end_cmd(1, depth); I++ }
    else if (c == ";" || c == "&" || c == "\n" || c == "(" || c == ")") { end_cmd(0, depth); I++ }
    else if (match(substr(S, I, 4096), /^[A-Za-z0-9_.\/:=@%+-]+/)) {
      # A run of plain characters in one step. One character at a time is
      # quadratic in mawk, and a hook has to answer on a 200KB command.
      WCUR = WCUR substr(S, I, RLENGTH); INW = 1; I += RLENGTH
    }
    else {
      # Unquoted { , } are marked: expand_word() reads brace expansion from them.
      WCUR = WCUR ((c == "{") ? B1 : (c == ",") ? B2 : (c == "}") ? B3 : c); INW = 1; I++
    }
  }
  if (!SOFT) end_cmd(0, depth)
}
