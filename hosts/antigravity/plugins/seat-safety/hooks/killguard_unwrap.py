import os
import re
from killguard_constants import LOOKUPS, WRAPPERS, NEVER_OPTION_VALUE, unparseable
from killguard_options import session_command, env_command, flock_command, long_variants

def merged_commands(readings):
    """Bound and merge command candidates without materializing duplicates."""
    seen = set()
    result = []
    for words in readings:
        state = tuple(words)
        if state in seen:
            continue
        seen.add(state)
        if len(seen) > 256:
            unparseable('more than 256 distinct readings')
        result.append(words)
    return result


def unwrap(words):
    """Stop at the wrapped command, not a kill word in that command's data."""
    i = 0
    while i < len(words):
        name = os.path.basename(words[i])
        if name in LOOKUPS or (name == 'command' and any(a in ('-v', '-V') for a in words[i+1:i+2])):
            return [[]]
        if name == 'runuser':
            return merged_commands(candidate
                    for boundary, texts in session_command(words[i+1:], name)
                    for candidate in (([words[i:]] if texts else [])
                                      + (unwrap(words[i+1+boundary:])
                                         if boundary < len(words) - i - 1
                                         else [words[i:]])))
        if name not in WRAPPERS:
            return [words[i:]]
        if name == 'env':
            return merged_commands(candidate for reading in env_command(words[i+1:])
                                   for candidate in unwrap(reading))
        if name == 'flock':
            return merged_commands(candidate
                    for boundary, texts in flock_command(words[i+1:])
                    for candidate in (([words[i:]] if texts else [])
                                      + unwrap(words[i+1+boundary:])))
        if name == 'taskset':
            i += 1
            joined_mask = False
            while i < len(words) and words[i].startswith('-'):
                option = long_variants(words[i], 'taskset')[0]
                i += 1
                if option == '--':
                    break
                if option.split('=', 1)[0] == '--pid' or (not option.startswith('--') and 'p' in option[1:]):
                    return [[]]
                if option.startswith('--') and '=' in option:
                    joined_mask = True
            if not joined_mask:
                i += 1
            continue
        i += 1
        while i < len(words):
            value = words[i]
            candidate = os.path.basename(value)
            if value.startswith('-'):
                i += 1
                if value != '--' and i < len(words) and not words[i].startswith('-') and os.path.basename(words[i]) not in NEVER_OPTION_VALUE | WRAPPERS:
                    i += 1
            elif re.fullmatch(r'\d+(?:\.\d+)?[smhd]?', value) or re.match(r'^[A-Za-z_][A-Za-z_0-9]*=', value):
                i += 1
            elif candidate in WRAPPERS:
                break
            else:
                return unwrap(words[i:])
    return [[]]


# killguard: end of module
