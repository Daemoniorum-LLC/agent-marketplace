# what a word EXPANDS to. Loaded with command-intent-words.awk and
# command-intent-rules.awk (see the header of the rules file).
#
# A word can run as something other than its literal text: `$'cr\x65ate'`
# is `create`, `{gh,} pr` is `gh pr`, `c$()reate` is `create`, and
# `$(echo gh) pr` is `gh pr`. The tokenizer leaves markers in the word for
# unquoted braces and for substitutions; expand_word() turns them into the
# list of texts the word can become. Each one is matched.
#
# Where an expansion cannot be read at all (nested braces, a letter range,
# more than 64 alternatives) the command is HARD-ambiguous rather than guessed.

function init_marks() {
  SQ = sprintf("%c", 39)
  B1 = sprintf("%c", 1); B2 = sprintf("%c", 2); B3 = sprintf("%c", 3)   # unquoted { , }
  B5 = sprintf("%c", 5); B6 = sprintf("%c", 6)                          # substitution n
  SUBRE = B5 "[0-9]+" B6
  WORK_LIMIT = 4000000   # characters rewritten by brace expansion, per command (see expand_word)
}

function hexval(h,   i, v) {
  for (i = 1; i <= length(h); i++) v = v * 16 + index("0123456789abcdef", tolower(substr(h, i, 1))) - 1
  return v
}
function octval(o,   i, v) {
  for (i = 1; i <= length(o); i++) v = v * 8 + substr(o, i, 1)
  return v
}
function chr(n) { return (n < 1 || n > 255) ? " " : sprintf("%c", n) }

# Backslash escapes as $'...', printf and `echo -e` read them.
function esc_decode(s,   out, i, n, c, x, rest, k) {
  if (!index(s, "\\")) return s   # nothing to decode; char-by-char is quadratic on a 200KB word
  n = length(s); i = 1
  while (i <= n) {
    c = substr(s, i, 1)
    if (c != "\\" || i == n) { out = out c; i++; continue }
    x = substr(s, i + 1, 1); rest = substr(s, i + 2, 8)
    if (x == "x" && rest ~ /^[0-9A-Fa-f]/) {
      k = (substr(rest, 2, 1) ~ /[0-9A-Fa-f]/) ? 2 : 1
      out = out chr(hexval(substr(rest, 1, k))); i += 2 + k
    }
    else if ((x == "u" || x == "U") && match(rest, /^[0-9A-Fa-f]+/)) { out = out chr(hexval(substr(rest, 1, RLENGTH))); i += 2 + RLENGTH }
    else if (x ~ /[0-7]/) {
      # Up to 4 octal digits, counted by hand: mawk's match() is not longest-match on `[0-7]?[0-7]?`.
      for (k = 1; k < 4 && substr(s, i + 1 + k, 1) ~ /[0-7]/; k++) ;
      out = out chr(octval(substr(s, i + 1, k))); i += 1 + k
    }
    else if (x == "c") { out = out " "; i += 3 }
    else { out = out ((x == "n") ? "\n" : (index("tabefrv", x)) ? " " : x); i += 2 }
  }
  return out
}

# The output of a substitution body, when it is a plain literal echo/printf.
# Sets LO_OK and LO_TEXT. Anything else is not read.
function literal_output(b,   t) {
  LO_OK = 0; LO_TEXT = ""
  if (b ~ /^[ \t]*$/) { LO_OK = 1; return }
  if (b ~ /[$`\\;|&<>()%\n]/ || b !~ /^[ \t]*(echo|printf)[ \t]/) return
  t = b
  sub(/^[ \t]*(echo|printf)[ \t]+(-n[ \t]+)?/, "", t)
  gsub(/["']/, "", t)
  sub(/[ \t]+$/, "", t)
  LO_OK = 1; LO_TEXT = t
}

# Markers back to what was typed; a substitution shows as <S>.
function plain(v) {
  gsub(B1, "{", v); gsub(B2, ",", v); gsub(B3, "}", v); gsub(SUBRE, "<S>", v)
  return v
}

# Markers replaced by what the substitution prints ("" when that is unknown).
function with_output(v,   n) {
  while (match(v, SUBRE)) {
    n = substr(v, RSTART + 1, RLENGTH - 2)
    v = substr(v, 1, RSTART - 1) SUBT[n] substr(v, RSTART + RLENGTH)
  }
  gsub(B1, "{", v); gsub(B2, ",", v); gsub(B3, "}", v)
  return v
}

# Expand the first unquoted {a,b} group of L[i] in place. Returns 1 if it did.
function expand_group(i,   s, o, rest, cl, inner, np, parts, m, pre, post) {
  s = L[i]; o = index(s, B1)
  if (!o) return 0
  rest = substr(s, o + 1); cl = index(rest, B3)
  pre = substr(s, 1, o - 1)
  if (!cl) { L[i] = pre "{" rest; return 1 }
  inner = substr(rest, 1, cl - 1); post = substr(rest, cl + 1)
  if (index(inner, B1)) { HARD = "it uses nested brace expansion, which cannot be read"; return 0 }
  if (!index(inner, B2)) {
    if (inner ~ /^[A-Za-z]\.\.[A-Za-z]/) HARD = "it uses a letter-range brace expansion, which cannot be read"
    L[i] = pre "{" inner "}" post
    return 1
  }
  np = split(inner, parts, B2)
  L[i] = pre parts[1] post
  for (m = 2; m <= np; m++) L[++LN] = pre parts[m] post
  if (LN > 64) HARD = "its brace expansion has more than 64 alternatives"
  return 1
}

# Word NW from its marked text: WV (as typed), ALTN alternatives in ALT
# (as typed) and ALTS (substitutions replaced by their output).
function expand_word(v,   i, more) {
  if (!index(v, B1) && !index(v, B2) && !index(v, B3) && !index(v, B5)) {
    # No markers: the common case, and the only one a 200KB word should pay for.
    WV[NW] = v; ALTN[NW] = 1; ALT[NW, 1] = v; ALTS[NW, 1] = v; WSUB[NW] = 0
    return
  }
  LN = 1; L[1] = v
  do {
    more = 0
    for (i = 1; i <= LN && HARD == ""; i++) {
      # a work budget, not a clock. Each step rewrites a whole alternative, so the cost is the
      # characters rewritten; 200KB of `{` was 13.8s. Over the budget is about the command, at any load.
      WORK += length(L[i])
      if (WORK > WORK_LIMIT) { HARD = "it is over the gate's work limit"; break }
      if (expand_group(i)) more = 1
    }
  } while (more && HARD == "")
  ALTN[NW] = LN
  for (i = 1; i <= LN; i++) { ALT[NW, i] = plain(L[i]); ALTS[NW, i] = with_output(L[i]) }
  WV[NW] = ALT[NW, 1]
  WSUB[NW] = (ALTS[NW, 1] != ALT[NW, 1])
}
