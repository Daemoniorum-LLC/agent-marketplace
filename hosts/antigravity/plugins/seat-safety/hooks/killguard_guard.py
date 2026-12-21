import os
import re
from killguard_constants import KILL_WORD, RESERVED, SHELLS, refuse, unparseable
from killguard_options import flock_command, session_command
from killguard_unwrap import unwrap
from killguard_lexer import Lexer, Token
from killguard_process import ProcessGuard

class Guard(ProcessGuard):
    def __init__(self):
        self.commands = []
        self.processes = {}
        self.ancestors = None

    def compile(self, tokens, depth=0, piped=False):
        if depth > 3:
            unparseable('shell nesting exceeds depth 3')
        words, heredocs, strings = [], [], []
        redirect = None
        case_stack = []

        def finish():
            nonlocal words, heredocs, strings
            self.add_command(words, heredocs, strings, depth, piped)
            words, heredocs, strings = [], [], []

        for token in tokens:
            for nested in token.nested:
                self.compile(nested, depth + 1, piped if token.kind == 'group' else False)
            if token.kind == 'sep':
                had_words = bool(words)
                finish()
                redirect = None
                if token.text in ('|', '|&'):
                    piped = True
                elif token.text != '\n' or had_words:
                    piped = False
                if token.text in (';;', ';&', ';;&') and case_stack:
                    case_stack[-1] = 'pattern'
                elif token.text == ')' and case_stack:
                    case_stack[-1] = 'body'
            elif token.kind == 'group':
                finish()
            elif token.kind == 'redirect':
                redirect = token.text
            elif token.kind == 'heredoc':
                heredocs.append(token)
            elif token.kind == 'word':
                if redirect:
                    if redirect == '<<<':
                        strings.append(token.text)
                    redirect = None
                    continue
                if not token.quoted and token.text == 'case' and not words:
                    case_stack.append('header')
                    continue
                if case_stack and case_stack[-1] != 'body':
                    if not token.quoted and token.text == 'in':
                        case_stack[-1] = 'pattern'
                    continue
                if not token.quoted and token.text == 'esac' and case_stack:
                    finish()
                    case_stack.pop()
                    continue
                if not words and not token.quoted and token.text in RESERVED:
                    continue
                words.append(token)
        finish()

    def nested_text(self, text, depth):
        if KILL_WORD.search(text):
            self.compile(Lexer(text).read(depth + 1), depth + 1)

    def add_command(self, tokens, heredocs, strings, depth, piped, dynamic=False):
        while tokens and re.match(r'^[A-Za-z_][A-Za-z_0-9]*=', tokens[0].text):
            tokens = tokens[1:]
        if not tokens:
            return
        original = [t.text for t in tokens]
        candidates = unwrap(original)
        self.commands.append((candidates, dynamic))
        if len(self.commands) > 256:
            unparseable('more than 256 simple commands')
        for words in candidates:
            self.add_reading(words, heredocs, strings, depth, piped)

    def add_reading(self, words, heredocs, strings, depth, piped):
        # Expansion of heredoc substitutions belongs to the outer shell,
        # even for a lookup or another command that does not execute its data.
        stdin_shell = bool(words) and os.path.basename(words[0]) in SHELLS | {'source', '.'} and not any(a != '-' and not a.startswith('-') for a in words[1:])
        for token in heredocs:
            if stdin_shell:
                self.nested_text(token.body, depth)
            elif not token.quoted:
                for nested in Lexer(token.body).expansions(depth):
                    self.compile(nested, depth + 1)
        if not words:
            return
        word, args = os.path.basename(words[0]), words[1:]
        if word == 'xargs':
            child, uncertain = self.xargs_command(args)
            if uncertain and any(KILL_WORD.search(arg) for arg in args):
                refuse('R3', 'xargs', detail='could not place xargs option values')
            if child:
                self.add_command([Token('word', value) for value in child], [], [], depth, False, True)
        if word == 'find':
            for i, arg in enumerate(args):
                if arg in ('-exec', '-execdir', '-ok', '-okdir'):
                    end = next((j for j in range(i+1, len(args)) if args[j] in (';', '+')), len(args))
                    child = args[i+1:end]
                    if child:
                        self.add_command([Token('word', value) for value in child], [], [], depth, False, True)
        if word == 'trap' and args:
            action = args[1] if args[0] == '--' and len(args) > 1 else args[0]
            self.nested_text(action, depth)
        if word == 'watch':
            self.nested_text(' '.join(self.watch_command(args)), depth)
        if word == 'flock':
            for _, texts in flock_command(args):
                for text in texts:
                    self.nested_text(text, depth)
        if word in {'su', 'runuser', 'script'}:
            for _, texts in session_command(args, word):
                for text in texts:
                    self.nested_text(text, depth)
        if word == 'eval':
            # eval joins its arguments; also inspect each explicit shell text.
            self.nested_text(' '.join(args), depth)
            for arg in args:
                self.nested_text(arg, depth)
        if word in SHELLS:
            for i, arg in enumerate(args):
                if arg == '-c' or (arg.startswith('-') and not arg.startswith('--') and 'c' in arg[1:]):
                    if i + 1 < len(args):
                        self.nested_text(args[i+1], depth)
                    break
        if stdin_shell and piped:
            refuse('R3', word, detail='shell text comes from a pipe')
        if word in SHELLS | {'source', '.'}:
            for text in strings:
                self.nested_text(text, depth)

    @staticmethod
    def xargs_command(args):
        values = {'-a', '--arg-file', '-d', '--delimiter', '-E', '--eof',
                  '-I', '--replace', '-L', '--max-lines', '-n', '--max-args',
                  '-P', '--max-procs', '-s', '--max-chars'}
        flags = {'-0', '--null', '-r', '--no-run-if-empty', '-t', '--verbose',
                 '-p', '--interactive', '-x', '--exit'}
        i = 0
        while i < len(args):
            arg = args[i]
            if arg == '--':
                return args[i+1:], False
            if not arg.startswith('-'):
                return args[i:], False
            if arg in values:
                if i+1 == len(args):
                    return [], True
                i += 2
            elif arg in flags or (arg.startswith('--') and arg.split('=', 1)[0] in values and '=' in arg) or (len(arg) > 2 and arg[:2] in values):
                i += 1
            else:
                return [], True
        return [], False

    @staticmethod
    def watch_command(args):
        values = {'-n', '--interval'}
        i = 0
        while i < len(args) and args[i].startswith('-'):
            arg = args[i]
            i += 1
            if arg == '--':
                break
            if arg in values and i < len(args):
                i += 1
        return args[i:]

# killguard: end of module
