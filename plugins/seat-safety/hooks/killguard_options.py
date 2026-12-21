import re
import shlex
from killguard_constants import unparseable

LONG_OPTIONS = {
    'env': 'argv0 block-signal chdir debug default-signal help ignore-environment '
           'ignore-signal list-signal-handling null split-string unset version',
    'flock': 'close command conflict-exit-code exclusive help nb no-fork nonblock '
             'shared timeout unlock verbose version wait',
    'script': 'append command echo flush force help log-in log-io log-out '
              'log-timing logging-format output-limit quiet return timing version',
    'su': 'command fast group help login preserve-environment pty session-command '
          'shell supp-group version whitelist-environment',
    'taskset': 'all-tasks cpu-list help pid version',
}
LONG_OPTIONS['runuser'] = LONG_OPTIONS['su'] + ' user'


def long_variants(arg, name):
    """An exact long name wins; otherwise retain every matching prefix."""
    option, equal, value = arg.partition('=')
    choices = ['--' + word for word in LONG_OPTIONS[name].split()]
    if not arg.startswith('--') or option == '--' or option in choices:
        return [arg]
    return [word + equal + value for word in choices if word.startswith(option)] or [arg]


def option_readings(args, name, short, long):
    """Merge equal-arity meanings and equal-position/user parser states."""
    pending, seen, boundaries, texts = [(0, False)], set(), set(), set()
    while pending:
        i, user = pending.pop()
        if (i, user) in seen:
            continue
        seen.add((i, user))
        if len(seen) > 256:
            unparseable('more than 256 distinct readings')
        if i >= len(args):
            boundaries.add(len(args))
            continue
        arg = args[i]
        if arg == '--':
            if name == 'flock':
                i += 1
            elif user:
                boundaries.add(i + 1)
                continue
            else:
                pending.append((i + 1, user))
                continue
        if i >= len(args) or arg == '--' or not arg.startswith('-'):
            if name == 'flock':
                boundary = min(i + 1, len(args))
                variants = long_variants(args[boundary], name) if boundary < len(args) else []
                if not variants:
                    boundaries.add(boundary)
                for variant in variants:
                    key, value, _ = option_value(args, boundary, {'c': 'c'}, {'--command': 'c'}, variant)
                    if key == 'c':
                        boundaries.add(len(args))
                        if value is not None:
                            texts.add(value)
                    else:
                        boundaries.add(boundary)
            elif user:
                boundaries.add(i)
            else:
                pending.append((i + 1, user))
            continue
        meanings = {}
        for variant in long_variants(arg, name):
            key, value, end = option_value(args, i, short, long, variant)
            meanings.setdefault(end, set()).add(key == 'u')
            if key == 'c' and value is not None:
                texts.add(value)
        for end, user_meanings in meanings.items():
            for takes_user in user_meanings:
                pending.append((end, user or takes_user))
    return [(boundary, sorted(texts)) for boundary in sorted(boundaries)]


def option_value(args, i, short, long, variant=None):
    """Read a value with getopt's attached-option rules."""
    arg = args[i] if variant is None else variant
    i += 1
    if not arg.startswith('-'):
        return None, None, i
    option, equal, value = arg.partition('=')
    if arg.startswith('--'):
        if option not in long:
            return None, None, i
        key = long[option]
        if equal:
            return key, value, i
    else:
        for offset, letter in enumerate(arg[1:], 2):
            if letter in short:
                key = short[letter]
                if arg[offset:]:
                    return key, arg[offset:], i
                break
        else:
            return None, None, i
    if i < len(args):
        return key, args[i], i + 1
    return key, None, i


def flock_command(args):
    short = {'w': 'w', 'E': 'E', 'c': 'c'}
    long = {'--wait': 'w', '--timeout': 'w', '--conflict-exit-code': 'E',
            '--command': 'c'}
    return option_readings(args, 'flock', short, long)


def session_options(name):
    """The value-taking session options shared by both parser stages."""
    short = {c: c for c in ('cEBIOTmo' if name == 'script' else 'cgGsw')}
    long = {'--command': 'c'}
    if name == 'script':
        long.update(dict(zip(('--echo', '--log-io', '--log-in', '--log-out',
                              '--log-timing', '--logging-format', '--output-limit'),
                             'EBIOTmo')))
    else:
        long.update({'--session-command': 'c', '--group': 'g', '--supp-group': 'G',
                     '--shell': 's', '--whitelist-environment': 'w'})
    if name == 'runuser':
        short['u'] = 'u'
        long['--user'] = 'u'
    return short, long


def session_command(args, name):
    short, long = session_options(name)
    return option_readings(args, name, short, long)


def env_command(args):
    """Yield every command reading permitted by env's option grammar."""
    short = {'u': 'u', 'C': 'C', 'S': 'S', 'a': 'a'}
    long = {'--unset': 'u', '--chdir': 'C', '--split-string': 'S',
            '--argv0': 'a'}
    flags = {'--ignore-environment', '--null', '--debug',
             '--list-signal-handling', '--block-signal', '--default-signal',
             '--ignore-signal', '--help', '--version'}
    pending, seen = [tuple(args)], set()
    while pending:
        args = pending.pop()
        if args in seen:
            continue
        seen.add(args)
        if len(seen) > 256:
            unparseable('more than 256 distinct readings')
        if not args or not args[0].startswith('-') or args[0] == '--':
            i = int(bool(args) and args[0] == '--')
            while i < len(args) and re.match(r'^[A-Za-z_][A-Za-z_0-9]*=', args[i]):
                i += 1
            yield list(args[i:])
            continue
        variants = long_variants(args[0], 'env')
        if variants != [args[0]]:
            pending.extend((v,) + args[1:] for v in variants)
            if len(variants) == 1:
                continue
            # Ambiguous env options also retain both unknown-option readings.
        arg, tail = args[0], args[1:]
        if arg.startswith('--'):
            option = arg.split('=', 1)[0]
            if option not in long:
                pending.append(tail)
                if option not in flags and '=' not in arg:
                    pending.append(tail[1:])
                continue
        else:
            letter = arg[1:2]
            if letter not in short:
                # The no-value reading continues through a short flag cluster.
                pending.append(('-' + arg[2:],) + tail if len(arg) > 2 else tail)
                if letter and letter not in 'i0v':
                    pending.append(tail if len(arg) > 2 else tail[1:])
                continue
        key, value, end = option_value(args, 0, short, long)
        if key == 'S':
            if value is None:
                unparseable('missing env split string')
            try:
                expanded = shlex.split(value)
            except ValueError:
                unparseable('unbalanced env split string')
            pending.append(tuple(expanded) + args[end:])
        else:
            pending.append(args[end:])


# killguard: end of module
