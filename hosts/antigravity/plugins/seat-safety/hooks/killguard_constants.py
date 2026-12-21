import re
import sys

KILL_WORD = re.compile(r'\b(?:kill|pkill|killall)\b')
KILLS = {'kill', 'pkill', 'killall'}
WRAPPERS = {'sudo', 'doas', 'nice', 'ionice', 'timeout', 'nohup', 'env',
            'command', 'exec', 'builtin', 'time', 'setsid', 'stdbuf', 'chrt',
            'taskset', 'flock', 'unbuffer', '!'}
RESERVED = {'do', 'then', 'else', 'elif', 'while', 'until', 'if', '{', '('}
SHELLS = {'bash', 'sh', 'zsh', 'dash', 'ksh', 'fish'}
LOOKUPS = {'type', 'which', 'whereis', 'hash'}
NEVER_OPTION_VALUE = KILLS | SHELLS | {'eval', 'xargs', 'find'}
ALWAYS = {'systemd', 'init', '(sd-pam)', 'tmux', 'tmux: server', 'sshd',
          'login', 'Xorg', 'Xwayland', 'dbus-daemon', 'dbus-broker', 'claude', 'claude-desktop'}
ANCESTRAL = {'bash', 'zsh', 'sh', 'dash', 'fish', 'ksh', 'node', 'codex', 'antigravity'}
REMEDY = ('Check with `ps -o pid,ppid,comm,args -p <pid>`. '
          'Kill only PIDs you started yourself, by their exact number. '
          'For a background task Claude Code started, use TaskStop. '
          "For an orphan, leave it, or kill the orphan's own PID.")


def refuse(rule, target='unknown', comm='unknown', detail=''):
    # Untrusted tokens can contain newlines; a refusal is exactly one message.
    detail = ' '.join(f'target {target}; comm {comm}; {detail}'.splitlines())
    print(f'seat-safety: {rule}: {detail}. {REMEDY}', file=sys.stderr)
    raise SystemExit(2)


def unparseable(detail):
    refuse('R5', detail=detail)


# killguard: end of module
