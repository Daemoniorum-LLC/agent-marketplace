# what a simple command's words MEAN for intent. Loaded after
# command-intent-expand.awk and command-intent-words.awk. Invoke with -v RS='\0' so the whole command is one
# record, and -v PART=<one of>:
#
#   status   ok | soft | hard:<reason>          (the default)
#   intent   every simple command with its words dequoted, and quoted DATA
#            replaced by <Q>. Code that an interpreter runs is read as a
#            command of its own, so it shows here unmasked.
#   flat     every word dequoted, nothing masked (the first-pass "could this
#            match at all" text).
#
# One part per run, because splitting a 400KB string in bash with ${x%%...}
# is quadratic (measured: 10s on a 200KB command) and awk answers in 6ms.
#
# hard = ambiguous whatever the pattern (an interpreter fed code that cannot
# be read before it runs; nesting past the depth cap). soft = this reader
# could not follow the quoting, which only matters when the pattern is present.
#
# A quoted word is kept (dequoted) when it is: the command word, an
# identifier-shaped word (`gh "pr" create`), a curl/wget/httpie URL target,
# or script-runner code. Everything else quoted is data and becomes <Q>.

function base(v) { sub(/^.*\//, "", v); return v }

# Does wrapper b's option word take the NEXT word as its value? Short options
# cluster (`sudo -iu root`), and the value-taking one is the last letter.
function takes_value(b, opt,   set, longs) {
  if (b == "env") { set = "uCS"; longs = "unset|chdir|split-string" }
  else if (b == "exec") set = "a"
  else if (b == "nice") { set = "n"; longs = "adjustment" }
  else if (b == "timeout") { set = "sk"; longs = "signal|kill-after" }
  else if (b == "xargs") { set = "IinPLdsEa"; longs = "max-args|max-procs|replace|delimiter|arg-file" }
  else if (b == "sudo" || b == "doas") { set = "ughpCDRTU"; longs = "user|group" }
  else if (b == "stdbuf") { set = "ioe"; longs = "input|output|error" }
  if (opt ~ /^--/) return (longs != "" && opt ~ ("^--(" longs ")$"))
  return (set != "" && index(set, substr(opt, length(opt), 1)) > 0)
}

# Index of the word that is really run: past assignments, reserved words and
# wrappers (env, command, exec, nice, nohup, timeout, xargs, sudo ...).
function cmd_index(depth,   k, v, b) {
  XARGS = 0; k = 1
  while (k <= NW) {
    v = WV[k]
    if (v ~ /^[A-Za-z_][A-Za-z0-9_]*\+?=/ || v ~ /^(if|then|else|elif|do|while|until|time|!|\{|\})$/) { k++; continue }
    b = base(v)
    if (b !~ /^(env|command|exec|nice|nohup|timeout|xargs|sudo|doas|builtin|stdbuf|setsid)$/) return k
    if (b == "xargs") XARGS = k
    k++
    while (k <= NW && WV[k] ~ /^-/) {
      if (WV[k] == "--") { k++; break }
      if (takes_value(b, WV[k])) {
        # `env -S 'cmd args'` splits its value into a command line: that is code.
        if (b == "env" && WV[k] ~ /S$|^--split-string$/ && k < NW) { CODE[k + 1] = "sh"; enqueue(WV[k + 1], depth + 1) }
        k++
      }
      k++
    }
    if (b == "timeout" && k <= NW) k++
  }
  return k
}

function stdin_kind() { return (SIN_KIND != "") ? SIN_KIND : PIPE_KIND }
function stdin_text() { return (SIN_KIND != "") ? SIN_TEXT : PIPE_TEXT }
function unreadable() {
  HARD = "it feeds an interpreter code from a pipe, herestring, heredoc, file descriptor or process substitution whose text cannot be read before it runs"
}
function take_code(text, raw, depth) {
  if (raw) RAWCODE = RAWCODE text "\n"; else enqueue(text, depth + 1)
}

# An interpreter with no code argument reads its code from stdin. Under
# xargs the stdin belongs to xargs — see do_xargs.
function use_stdin(raw, depth,   kind) {
  if (XARGS) return
  kind = stdin_kind()
  if (kind == "text") take_code(stdin_text(), raw, depth)
  else if (kind == "dyn" || kind == "unk") unreadable()
}

# Word k is where an interpreter would name a script. Stdin by another name
# (/dev/stdin, /dev/fd/0) and a process substitution are code we must read;
# any other fd cannot be traced. A plain file name is the known limitation.
function script_arg(k, raw, depth,   v) {
  v = WV[k]
  if (v ~ /^(\/dev\/stdin|\/dev\/fd\/0|\/proc\/self\/fd\/0)$/) use_stdin(raw, depth)
  else if (v ~ /^\/dev\/fd\/|^\/proc\/[^\/]+\/fd\//) unreadable()
  else if (WP[k] == "ok") take_code(WPT[k], raw, depth)
  else if (WP[k] == "unk") unreadable()
}

function do_shell(c, depth,   k, v, havec, sflag, t) {
  for (k = c + 1; k <= NW; k++) {
    v = WV[k]
    if (v == "--" || v == "-") { k++; break }
    if (v ~ /^--(rcfile|init-file)$/) { k++; continue }
    if (v ~ /^--/) continue
    if (v !~ /^[-+]./) break
    if (v ~ /^-[A-Za-z]*c/) havec = 1
    if (v ~ /^-[A-Za-z]*s/) sflag = 1
    # Each o/O in a cluster takes one following word: `bash -co pipefail CODE`.
    t = v; k += gsub(/[oO]/, "", t)
  }
  if (havec) { if (k <= NW) { CODE[k] = "sh"; enqueue(WV[k], depth + 1) } }
  else if (k > NW || sflag) use_stdin(0, depth)
  else script_arg(k, 0, depth)
}

# python/node/perl/ruby. A gate cannot parse their code, so the code argument
# is kept whole: ANY trigger text inside it counts as executed.
function do_runner(b, c, depth,   k, v) {
  for (k = c + 1; k <= NW; k++) {
    v = WV[k]
    if (v == "-") { use_stdin(1, depth); return }
    if (v == "--") return
    if (v !~ /^-/) { script_arg(k, 1, depth); return }
    if (b ~ /^python/) {
      if (v == "-m") return
      if (v ~ /^-[WX]$/) { k++; continue }
      if (v ~ /^-[A-Za-z]*c$/) { CODE[k + 1] = "raw"; return }
      if (v ~ /^-[A-Za-z]*c./) { CODE[k] = "raw"; return }
    } else if (b ~ /^node/) {
      if (v ~ /^(-e|--eval|-p|--print|-pe)$/) { CODE[k + 1] = "raw"; return }
      if (v ~ /^--(eval|print)=/ || v ~ /^-[ep]./) { CODE[k] = "raw"; return }
      if (v ~ /^(-r|--require|--import|--loader)$/) k++
    } else {
      if (v ~ /^-[A-Za-z0-9]*[eE]$/) { CODE[k + 1] = "raw"; return }
      if (v ~ /^-[A-Za-z0-9]*[eE]./) { CODE[k] = "raw"; return }
    }
  }
  use_stdin(1, depth)
}

# curl/wget/fetch: a quoted word is a target unless it is a data flag's value.
# `-K -` reads the request itself from stdin.
function do_url(c, depth,   k, v) {
  URLMODE = 1
  for (k = c + 1; k <= NW; k++) {
    v = WV[k]
    if (v ~ /^(-d|--data|--data-[a-z-]+|--json|-F|--form|--form-string|-H|--header|-T|--upload-file|--post-data|--body-data)$/) DATA[k + 1] = 1
    else if (v ~ /^--(data[a-z-]*|json|form[a-z-]*|header|upload-file|post-data|body-data)=/ || v ~ /^-[dFHT]./) DATA[k] = 1
    else if ((v ~ /^(-K|--config)$/ && WV[k + 1] == "-") || v ~ /^(-K-|--config=-)$/) use_stdin(1, depth)
  }
}

# httpie: only the first positional word that is not a METHOD is the URL.
function do_httpie(c,   k) {
  URLMODE = 2
  for (k = c + 1; k <= NW; k++) if (WV[k] !~ /^-/ && WV[k] !~ /^[A-Z]+$/) { URLIDX = k; return }
}

# xargs appends what it reads on stdin to the command it runs. Readable text
# is matched as that command line; an interpreter fed unreadable text is not
# something a gate can read.
function do_xargs(c, interp, depth,   k, cmdline) {
  if (stdin_kind() == "text") {
    for (k = c; k <= NW; k++) cmdline = cmdline WV[k] " "
    RAWCODE = RAWCODE cmdline stdin_text() "\n"
    if (interp) enqueue(stdin_text(), depth + 1)
  }
  else if (interp && stdin_kind() != "" && stdin_kind() != "file") unreadable()
}

# What this command writes into a pipe, when that is plain literal text.
# printf's %s and backslash escapes are applied; anything else is unknown.
function producer(b, c,   k, t, d) {
  if (b == "cat" && NW == c && SIN_KIND == "text") { PROD_KIND = "text"; PROD_TEXT = SIN_TEXT; return }
  if (b != "echo" && b != "printf") return
  for (k = c + 1; k <= NW; k++) if (WD[k]) return
  if (b == "printf") {
    t = WV[c + 1]
    for (k = c + 2; k <= NW && index(t, "%s"); k++) sub(/%s/, WV[k], t)
    gsub(/%%/, "", t)
    if (index(t, "%")) return
    t = esc_decode(t)
  } else {
    for (k = c + 1; k <= NW; k++) if (WV[k] !~ /^-[neE]+$/) t = t (t == "" ? "" : " ") WV[k]
    d = esc_decode(t)
    if (d != t) t = d "\n" t
  }
  PROD_KIND = "text"; PROD_TEXT = t
}

# The command's words as one line. `out` picks the reading with substitution
# output in place; `combo` picks one alternative per brace-expanded word.
function emit_line(c, combo, out,   k, j, v, w, line, flat) {
  for (k = 1; k <= NW; k++) {
    j = combo % ALTN[k] + 1; combo = int(combo / ALTN[k])
    v = out ? ALTS[k, j] : ALT[k, j]
    if (CODE[k] == "sh") w = "<Q>"
    else if (CODE[k] == "raw" || !WQ[k] || WD[k] || k <= c) w = v
    else if (URLMODE == 1) w = DATA[k] ? "<Q>" : v
    else if (URLMODE == 2 && k == URLIDX) w = v
    else w = (v ~ /^[A-Za-z_][A-Za-z0-9_-]*$/) ? v : "<Q>"
    line = line (k > 1 ? " " : "") w
    flat = flat (k > 1 ? " " : "") v
  }
  INTENT = INTENT line "\n"
  FLAT = FLAT flat "\n"
}

function process_cmd(depth,   c, b, k, w, interp, combos, anysub, n) {
  for (k = 1; k <= NW + 1; k++) { CODE[k] = ""; DATA[k] = 0 }
  URLMODE = 0; URLIDX = 0
  c = cmd_index(depth)
  b = (c <= NW && !WD[c]) ? base(WV[c]) : ""
  interp = (b ~ /^(bash|sh|zsh|dash|ksh|eval|python[0-9.]*|node|nodejs|perl|ruby)$/)
  if (XARGS) do_xargs(c, interp || c > NW, depth)
  if (b ~ /^(bash|sh|zsh|dash|ksh)$/) do_shell(c, depth)
  else if (b == "eval") {
    for (k = c + 1; k <= NW; k++) { w = w (k > c + 1 ? " " : "") WV[k]; if (WQ[k]) CODE[k] = "sh" }
    if (w != "") enqueue(w, depth + 1)
  }
  else if (b == "trap") {
    # `trap 'code' SIGNAL`: the first non-option word is code the shell runs.
    for (k = c + 1; k <= NW && WV[k] ~ /^-[lp-]/; k++) if (WV[k] != "--") return
    if (k < NW && WV[k] != "-" && WV[k] != "") { CODE[k] = "sh"; enqueue(WV[k], depth + 1) }
  }
  else if ((b == "source" || b == ".") && c < NW) script_arg(c + 1, 0, depth)
  else if (interp) do_runner(b, c, depth)
  else if (b ~ /^(curl|wget|fetch)$/) do_url(c, depth)
  else if (b ~ /^(http|https|httpie|xh)$/) do_httpie(c)
  producer(b, c)

  combos = 1
  for (k = 1; k <= NW; k++) { combos *= ALTN[k]; if (WSUB[k]) anysub = 1 }
  if (combos > 64) { HARD = "its brace expansion has more than 64 alternatives"; combos = 1 }
  for (n = 0; n < combos; n++) { emit_line(c, n, 0); if (anysub) emit_line(c, n, 1) }
}

{ CMD = $0 }

END {
  init_marks()
  enqueue(CMD, 0)
  for (qi = 1; qi <= QN && !SOFT; qi++) tokenize(QT[qi], QD[qi])
  if (PART == "intent") printf "%s%s", INTENT, RAWCODE
  else if (PART == "flat") printf "%s%s", FLAT, RAWCODE
  else print (HARD != "") ? "hard:" HARD : (SOFT ? "soft" : "ok")
}
