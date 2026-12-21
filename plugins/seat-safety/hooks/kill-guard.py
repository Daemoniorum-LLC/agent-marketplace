#!/usr/bin/env python3
"""A read-only shell signal guard. No submitted shell text is ever executed."""
import importlib
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HOOK_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HOOK_DIR)
MODULES = ('killguard_constants', 'killguard_lexer', 'killguard_options',
           'killguard_profile', 'killguard_process', 'killguard_unwrap', 'killguard_guard')
REMEDY = ('Check with `ps -o pid,ppid,comm,args -p <pid>`. '
          'Kill only PIDs you started yourself, by their exact number. '
          'For a background task Claude Code started, use TaskStop. '
          "For an orphan, leave it, or kill the orphan's own PID.")
INPUT_BYTES = sys.stdin.buffer.read()


def fail_closed(message):
    try:
        data = json.loads(INPUT_BYTES.decode('utf-8'))
    except (ValueError, TypeError, RecursionError):
        if not re.search(rb'\b(?:kill|pkill|killall)\b', INPUT_BYTES):
            raise SystemExit(0)
    else:
        if not isinstance(data, dict) or data.get('tool_name') != 'Bash':
            raise SystemExit(0)
        tool_input = data.get('tool_input')
        if not isinstance(tool_input, dict):
            raise SystemExit(0)
        text = tool_input.get('command')
        if not isinstance(text, str) or not re.search(r'\b(?:kill|pkill|killall)\b', text):
            raise SystemExit(0)
    print('seat-safety: R5: target unknown; comm unknown; '
          f'{message}. {REMEDY}', file=sys.stderr)
    raise SystemExit(2)


for module in MODULES:
    try:
        with open(os.path.join(HOOK_DIR, module + '.py'), 'rb') as source:
            complete = source.read().endswith(b'# killguard: end of module\n')
    except OSError:
        complete = False
    if not complete:
        fail_closed(f'guard modules failed to load: {module}')

for module in MODULES:
    try:
        importlib.import_module(module)
    except Exception as error:
        name = error.name if isinstance(error, ImportError) else module
        fail_closed(f'guard modules failed to load: {name}')

KILL_WORD = sys.modules['killguard_constants'].KILL_WORD
Lexer = sys.modules['killguard_lexer'].Lexer
Guard = sys.modules['killguard_guard'].Guard


def main():
    try:
        text = INPUT_BYTES.decode('utf-8')
    except UnicodeDecodeError:
        fail_closed('input could not be read: not UTF-8')
    try:
        data = json.loads(text)
    except RecursionError:
        fail_closed('input could not be read: nested too deep')
    except (ValueError, TypeError):
        fail_closed('input could not be read: not JSON')
    if not isinstance(data, dict) or data.get('tool_name') != 'Bash':
        return
    tool_input = data.get('tool_input')
    if not isinstance(tool_input, dict):
        return
    text = tool_input.get('command')
    if not isinstance(text, str) or not KILL_WORD.search(text):
        return
    guard = Guard()
    guard.compile(Lexer(text).read())
    guard.judge()


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        fail_closed(f'guard failed: {type(error).__name__}')
