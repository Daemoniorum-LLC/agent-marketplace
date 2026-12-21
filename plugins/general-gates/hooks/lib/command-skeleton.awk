# Reduces a raw shell command line to a "skeleton": the words the shell
# itself would actually execute, with the CONTENT of single-quoted strings,
# double-quoted strings, and heredoc bodies replaced by a neutral placeholder
# — UNLESS that content contains a live command-substitution marker ($ or a
# backtick), in which case it is left untouched so a hidden `git push` inside
# `-d "$(git push origin main)"` still gets scanned (P1: no false negative
# ever comes from stripping something that could actually execute).
#
# Single-quoted text and a QUOTED heredoc delimiter's body (`<<'EOF'`) are
# always 100% shell-inert (no expansion of any kind happens inside them), so
# those are stripped unconditionally. An UNQUOTED heredoc (`<<EOF`) undergoes
# the same expansion as a double-quoted string, so its body follows the same
# is_inert() rule.
#
# Prints "GATE-AMBIGUOUS" and nothing else if quoting/heredoc structure can't
# be resolved (unterminated quote, unterminated heredoc) — callers must treat
# that as "cannot classify" and gate (P3), never as a pass.
#
# Invoke with -v RS='\0' so the whole (possibly multi-line) command arrives
# as a single record in $0 with embedded newlines intact.
#
# Nested expansions have their own quoting rules. A misplaced closing quote
# can hide a command. Handle escapes explicitly and report GATE-AMBIGUOUS
# when nested syntax or stacked heredocs prevent reliable classification.
#
# `-v KEEP_INERT=1` emits inert quoted CONTENT verbatim instead
# of <Q>. Default (unset/0) output is byte-identical to before — every caller
# that classifies INTENT keeps the stripping behaviour, unchanged, because
# stripping is exactly what makes a mention distinguishable from an execution.
#
# The one caller that opts in is lib/gated-repo.sh, which needs the OPPOSITE
# thing for a narrower question: `cd "/abs/path" && git push` names the
# repository the push will run in, and <Q> throws that name away. It is never
# used for intent — it is used ONLY to read the argument of a `cd`/`pushd`/
# `git -C` whose EXISTENCE was already established from the default (stripping)
# skeleton, and a disagreement in the count of those between the two modes is
# treated as unresolvable rather than reconciled. So a quoted MENTION of a
# `cd` can only ever cause a refusal here, never a wrong directory.

function emit_quoted(content) {
  # KEEP_INERT is unset (empty) unless a caller passes -v KEEP_INERT=1, and awk
  # compares an unset variable equal to both "" and 0 — so the default path is
  # the historical one with no explicit initialisation needed.
  if (KEEP_INERT == 1) return " " content " "
  return " <Q> "
}

function is_inert(str) {
  return (index(str, "$") == 0 && index(str, "`") == 0)
}

# heredoc_sub_end(s, j, n): j is the index of a `$(` inside a double-quoted string. If what follows is exactly
#   $( [blanks] cat [blanks] << or <<- [blanks] 'DELIM' or "DELIM" <newline> body lines DELIM [blanks/newlines] )
# returns the index of the closing `)`; otherwise 0. A QUOTED delimiter means bash expands nothing in the body and
# `cat` only prints it, so the whole form is inert. Anything else (an unquoted delimiter, another command, an extra
# argument, text after the delimiter on the marker line, text between the terminator and the `)`, an unterminated
# body) returns 0 and the caller treats it as ambiguous, as before.
function heredoc_sub_end(s, j, n,    k, dash, q, ds, d, nl, pos, le, line, cl) {
  k = j + 2
  while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
  if (substr(s, k, 3) != "cat") return 0
  k += 3
  while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
  if (substr(s, k, 2) != "<<") return 0
  k += 2
  dash = 0
  if (substr(s, k, 1) == "-") { dash = 1; k++ }
  while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
  q = substr(s, k, 1)
  if (q != SQ && q != "\"") return 0
  k++
  ds = k
  while (k <= n && substr(s, k, 1) ~ /[A-Za-z0-9_]/) k++
  d = substr(s, ds, k - ds)
  if (d == "" || substr(s, k, 1) != q) return 0
  k++
  while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
  if (substr(s, k, 1) != "\n") return 0
  pos = k + 1
  while (pos <= n) {
    le = index(substr(s, pos), "\n")
    if (le == 0) return 0
    line = substr(s, pos, le - 1)
    cl = line
    if (dash) gsub(/^\t+/, "", cl)
    # Inside $( ) bash also ends the body at a line that starts with the delimiter and is followed by `)`
    # (`EOF)`, `EOF )`), so a line that starts with the delimiter and is not exactly it is read differently by
    # bash and by this scan. Do not guess which: refuse.
    if (substr(cl, 1, length(d)) == d && cl != d) return 0
    pos += le
    if (cl == d) {
      while (substr(s, pos, 1) == " " || substr(s, pos, 1) == "\t" || substr(s, pos, 1) == "\n") pos++
      return (substr(s, pos, 1) == ")") ? pos : 0
    }
  }
  return 0
}

{
  s = $0
  n = length(s)
  out = ""
  i = 1
  ambiguous = 0
  SQ = sprintf("%c", 39)  # apostrophe, kept out of literal awk-string escaping entirely

  while (i <= n) {
    c = substr(s, i, 1)

    if (c == "$" && substr(s, i + 1, 1) == "$") {
      # `$$` is bash's PID special parameter — a single, complete 2-char
      # token consumed as-is, never the start of anything else. Without
      # this, the scanner would revisit the SECOND `$` on the next
      # iteration and — if a `'` immediately follows — misidentify it as
      # opening a genuine `$'...'` (below), applying escape-aware scanning
      # to what real bash treats as an ordinary bare `'...'`. Peeling pairs
      # off the FRONT of any `$$$$...` run here (not just handling exactly
      # two) correctly leaves a lone, real `$` for the branch below only
      # when the run's length is odd, matching real bash's own left-to-right
      # pairing — a confirmed P1 false negative otherwise (e.g. `$$'\' ; git
      # push ; ...#'` swallows the push with no ambiguous fallback).
      out = out "$$"
      i += 2
      continue
    }

    if (c == "$" && substr(s, i + 1, 1) == SQ) {
      # ANSI-C quoting ($'...') supports backslash escapes INSIDE the
      # quote — \' embeds a literal quote without closing the string,
      # unlike a bare '...', which has NO escape processing at all in real
      # bash. Scanning $'...' with the bare-single-quote branch below (a
      # naive "next literal quote, no escapes" search) mis-terminates on
      # the first \', and two such mis-terminations elsewhere in the same
      # command re-balance quote parity and silently swallow whatever
      # real, live, executing text falls between them — same shape of P1
      # false negative as the $(...)-in-double-quotes case above, verified
      # against real bash (see command-intent.test.ts).
      j = i + 2
      found = 0
      while (j <= n) {
        cj = substr(s, j, 1)
        if (cj == "\\") { j += 2; continue }
        if (cj == SQ) { found = 1; break }
        j++
      }
      if (!found) { ambiguous = 1; break }
      content = substr(s, i + 2, j - i - 2)
      if (is_inert(content)) {
        out = out emit_quoted(content)
      } else {
        out = out " " content " "
      }
      i = j + 1
      continue
    }

    if (c == SQ) {
      j = index(substr(s, i + 1), SQ)
      if (j == 0) { ambiguous = 1; break }
      # Single-quoted text is unconditionally inert (no expansion of any kind
      # happens inside it in real bash), so it is always emit_quoted's case.
      out = out emit_quoted(substr(s, i + 1, j - 1))
      i = i + 1 + j
      continue
    }

    if (c == "\"") {
      j = i + 1
      found = 0
      nested_sub = 0
      cleaned = ""
      segstart = i + 1
      while (j <= n) {
        cj = substr(s, j, 1)
        if (cj == "\\") { j += 2; continue }
        if (cj == "\"") { found = 1; break }
        # $(...) or `...` opens its OWN nested shell-parsing context — a
        # quote inside it (e.g. "$(bar 'x"y')") does not close THIS outer
        # double quote in real bash, but a naive forward scan for the next
        # bare `"` cannot tell the difference and mis-terminates here. Two
        # such mis-terminations elsewhere in the same command re-balance
        # quote parity and silently swallow whatever real, live, executing
        # text falls between them (a confirmed P1 false negative — see
        # command-intent.test.ts's "nested command substitution" case).
        # Rather than recursively re-parsing the substitution correctly,
        # bail to ambiguous the instant one is seen: ambiguous also gates
        # (P1/P3), so this can only ever be MORE conservative, never less.
        # ${...} parameter expansion gets the identical nested-parsing
        # treatment from real bash as $(...) and `...` — a quote inside it
        # (e.g. "${x:-'a"b'}") does not close the OUTER double quote either,
        # confirmed against real bash (see command-intent.test.ts's
        # "${...}" case) — so it must bail here for the same reason.
        # One exception: a quoted-delimiter heredoc read by `cat` inside $( ) (spec 3.5). Its body is never
        # expanded, so the whole form is skipped, and what is left of the string is checked as before.
        if (substr(s, j, 2) == "$(") {
          e = heredoc_sub_end(s, j, n)
          if (e > 0) { cleaned = cleaned substr(s, segstart, j - segstart); segstart = e + 1; j = e + 1; continue }
        }
        if (cj == "`" || substr(s, j, 2) == "$(" || substr(s, j, 2) == "${") { nested_sub = 1; break }
        j++
      }
      if (nested_sub) { ambiguous = 1; break }
      if (!found) { ambiguous = 1; break }
      content = cleaned substr(s, segstart, j - segstart)
      if (is_inert(content)) {
        out = out emit_quoted(content)
      } else {
        out = out " " content " "
      }
      i = j + 1
      continue
    }

    if (substr(s, i, 3) == "<<<" && !HERESTRING_AS_HEREDOC) {
      # a herestring is not a heredoc. Read as one, `<<<'x y'` took
      # the quoted word for a delimiter, found no body, and bailed to
      # ambiguous. The word after it is scanned by the ordinary quote rules.
      # `-v HERESTRING_AS_HEREDOC=1` keeps the old reading, which
      # command-intent.sh uses as a floor.
      out = out "<<<"
      i += 3
      continue
    }

    if (substr(s, i, 2) == "<<") {
      k = i + 2
      dash = 0
      if (substr(s, k, 1) == "-") { dash = 1; k++ }
      while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
      quote = ""
      qc = substr(s, k, 1)
      if (qc == SQ || qc == "\"") { quote = qc; k++ }
      delimstart = k
      while (k <= n && substr(s, k, 1) ~ /[A-Za-z0-9_]/) k++
      delim = substr(s, delimstart, k - delimstart)

      if (delim == "") {
        out = out c
        i++
        continue
      }
      if (quote != "" && substr(s, k, 1) == quote) k++

      nl = index(substr(s, k), "\n")
      if (nl == 0) { ambiguous = 1; break }
      restofline = substr(s, k, nl - 1)
      if (index(restofline, "<<") != 0) {
        # A second (or later) heredoc redirect on the SAME line — real bash
        # chains their bodies one after another (this heredoc's body, then
        # the next one's, in declaration order), which this
        # one-heredoc-per-marker scan has no way to follow correctly. The
        # alternative — silently treating the next heredoc's body as
        # ordinary top-level text — lets a stray quote inside it desync
        # scanning and swallow real, live text the same way the fixes above
        # do (a confirmed P1 false negative — see command-intent.test.ts's
        # "stacked heredocs" case). Bail rather than risk that.
        ambiguous = 1
        break
      }
      out = out " " restofline
      bodystart = k + nl

      pos = bodystart
      termpos = 0
      termlineend = 0
      while (1) {
        rest = substr(s, pos)
        le = index(rest, "\n")
        if (le == 0) { line = rest; nextpos = n + 1; thislineend = 0 }
        else { line = substr(rest, 1, le - 1); nextpos = pos + le; thislineend = pos + le - 1 }
        ismatch = 0
        if (dash) {
          checkline = line
          gsub(/^\t+/, "", checkline)
          if (checkline == delim) ismatch = 1
        } else {
          if (line == delim) ismatch = 1
        }
        if (ismatch) { termpos = pos; termlineend = thislineend; break }
        if (le == 0) break
        pos = nextpos
      }
      if (termpos == 0) { ambiguous = 1; break }
      body = substr(s, bodystart, termpos - bodystart)
      if (quote != "" || is_inert(body)) {
        out = out emit_quoted(body)
      } else {
        out = out " " body " "
      }
      if (termlineend == 0) { i = n + 1 } else { i = termlineend + 1 }
      continue
    }

    out = out c
    i++
  }

  if (ambiguous) {
    print "GATE-AMBIGUOUS"
  } else {
    print out
  }
}
