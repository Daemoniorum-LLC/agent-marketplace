# git-globals.sh: git's global options before a gated verb (spec 07 §3.11).
#
# `git -c user.name=x commit`, `git -C . -c k=v commit` and `git -c k=v -C <dir> --no-pager commit` commit exactly
# what `git -C <dir> commit` would. gated-repo.sh reads only a leading `-C`, and selection.sh at most one `-C`/`-c`, so
# these forms used to be an unknown selection (every rule could-not-look) or, with `-C` after `-c`, no repository at
# all (nothing enforced). git_globals_normalize folds the global options of the command's one gated invocation into a
# single `git -C <dir>`, which both readers understand. It never guesses: anything it cannot read, or that could change
# which repository, work tree or files are selected, makes it return 1, and the caller keeps the original command,
# which stays an unknown selection (strict refuses).

# A -c key whose value cannot change the repository, the work tree, the index or the selected paths, and that names no
# program for git to run: identity, signing switches, the message and display. A key that runs a program (core.editor,
# core.pager, gpg.program, gpg.<format>.program, gpg.ssh.defaultKeyCommand, trailer.<key>.cmd/.command) is left out
# even inside an allowed namespace: the program could stage files into the commit. Anything else (core.worktree,
# include.path, core.bare, alias.*, …) is refused.
_gg_key_ok() { # <key, lower case>
  case "$1" in
    user.* | author.* | committer.* | commit.* | gpg.format | gpg.mintrustlevel | tag.gpgsign | color.* | advice.* \
      | i18n.* | trailer.separators | trailer.where | trailer.ifexists | trailer.ifmissing | trailer.*.key \
      | trailer.*.where | trailer.*.ifexists | trailer.*.ifmissing | core.quotepath | core.commentchar \
      | core.commentstring) return 0 ;;
  esac
  return 1
}

# A core key that names a program, or a directory of programs, git runs. Kept out of push's core.<name> form below.
_gg_core_runs_program() { # <key, lower case>
  case "$1" in
    core.editor | core.pager | core.sshcommand | core.gitproxy | core.hookspath | core.fsmonitor | core.askpass \
      | core.alternaterefscommand) return 0 ;;
  esac
  return 1
}

# git_globals_normalize <command> <verb>: prints <command> with the global options of its one `git … <verb>` folded
# into `git [-C <dir>]`. Returns 1, printing nothing, when there is not exactly one such invocation, or when an option
# is not one it can read: then the caller keeps the original command.
git_globals_normalize() {
  local cmd="$1" verb="$2" opt re whole lead opts trail before after rest dir="" tok key i
  local -a toks
  opt='(-[Cc][[:space:]]+[^[:space:];&|()]+|--?[^[:space:];&|()]+)'
  re="(^|[[:space:];&|(])git(([[:space:]]+$opt)*)[[:space:]]+$verb([^[:alnum:]_.-]|$)"
  [[ $cmd =~ $re ]] || return 1
  whole="${BASH_REMATCH[0]}"; lead="${BASH_REMATCH[1]}"; opts="${BASH_REMATCH[2]}"; trail="${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}"
  before="${cmd%%"$whole"*}"; after="${cmd:${#before}+${#whole}}"
  rest="$trail$after"
  [[ $rest =~ $re ]] && return 1            # a second gated invocation: selection.sh refuses it anyway
  [ -n "$opts" ] || { printf '%s' "$cmd"; return 0; }
  # Quotes, expansion, escapes or globs in the options: their value is not the text.
  case "$opts" in *[\'\"\$\`\\*?[]*) return 1 ;; esac
  read -ra toks <<<"$opts"
  for ((i = 0; i < ${#toks[@]}; i++)); do
    tok="${toks[i]}"
    case "$tok" in
      -C)
        tok="${toks[++i]:-}"; [ -n "$tok" ] || return 1
        case "$tok" in /*) dir="$tok" ;; *) dir="${dir:+$dir/}$tok" ;; esac ;;
      -c)
        tok="${toks[++i]:-}"; [ -n "$tok" ] || return 1
        key="${tok%%=*}"; key="${key,,}"
        _gg_key_ok "$key" && continue
        # The one form push accepted before: a core setting with a plain value (selection.sh, spec 21 §3.1), unless
        # the setting names a program.
        [[ $verb = push && $tok =~ ^core[.][a-zA-Z]+=[[:alnum:]]+$ ]] && ! _gg_core_runs_program "$key" && continue
        return 1 ;;
      --no-pager | -P | --no-replace-objects | --no-optional-locks | --no-advice) ;;
      *) return 1 ;;                          # --git-dir, --work-tree, --namespace, --bare, --exec-path, …
    esac
  done
  printf '%s%sgit%s %s%s' "$before" "$lead" "${dir:+ -C $dir}" "$verb" "$rest"
}
