from dataclasses import dataclass, field
from killguard_constants import unparseable

@dataclass
class Token:
    kind: str
    text: str = ''
    quoted: bool = False
    nested: list = field(default_factory=list)
    body: str = ''
    end: int = 0


class Lexer:
    """Quote-aware shell words, separators, groups, and deferred heredoc data."""

    def __init__(self, text):
        self.text = text
        self.i = 0

    def backtick(self, depth):
        self.i += 1
        content = []
        while self.i < len(self.text):
            c = self.text[self.i]
            self.i += 1
            if c == '`':
                return Lexer(''.join(content)).read(depth + 1)
            if c == '\\' and self.i < len(self.text) and self.text[self.i] in '\\$`\n':
                c = self.text[self.i]
                self.i += 1
                if c == '\n':
                    continue
            content.append(c)
        unparseable('unterminated backtick substitution')

    def expansions(self, depth):
        """Only substitutions expand in a non-shell, unquoted heredoc body.

        Quote characters there are data; backslashes can escape $, ` and \\.
        """
        nested = []
        while self.i < len(self.text):
            if self.text[self.i] == '\\' and self.i+1 < len(self.text) and self.text[self.i+1] in '$`\\\n':
                self.i += 2
            elif self.text.startswith('$(', self.i):
                self.i += 2
                nested.append(self.read(depth + 1, ')'))
            elif self.text[self.i] == '`':
                nested.append(self.backtick(depth))
            else:
                self.i += 1
        return nested

    def word(self, depth, delimiter=False):
        value, nested = [], []
        quoted = False
        quote = None
        while self.i < len(self.text):
            c = self.text[self.i]
            if quote is None and (c.isspace() or c in ';|&()< >'):
                break
            if quote in ("'", "$'"):
                self.i += 1
                if c == "'":
                    quote = None
                elif quote == "$'" and c == '\\' and self.i < len(self.text):
                    escaped = self.text[self.i]
                    self.i += 1
                    value.append({'n':'\n', 't':'\t', 'r':'\r'}.get(escaped, escaped))
                else:
                    value.append(c)
                continue
            if c == '"':
                quoted = True
                quote = None if quote == '"' else '"'
                self.i += 1
                continue
            if quote is None and (c == "'" or self.text.startswith("$'", self.i)):
                quoted = True
                quote = "$'" if c == '$' else "'"
                self.i += len(quote)
                continue
            if c == '\\':
                self.i += 1
                if self.i == len(self.text):
                    unparseable('unfinished escape')
                escaped = self.text[self.i]
                self.i += 1
                if escaped == '\n':
                    continue
                quoted = True
                if quote == '"' and escaped not in '$`"\\':
                    value.append('\\')
                value.append(escaped)
                continue
            if not delimiter and self.text.startswith('$(', self.i):
                self.i += 2
                nested.append(self.read(depth + 1, ')'))
                value.append('$(...)')
                continue
            if not delimiter and c == '`':
                nested.append(self.backtick(depth))
                value.append('`...`')
                continue
            value.append(c)
            self.i += 1
        if quote is not None:
            unparseable('unbalanced quote')
        return Token('word', ''.join(value), quoted, nested, end=self.i)

    def heredoc_bodies(self, pending):
        for token, strip_tabs in pending:
            body = []
            while self.i < len(self.text):
                end = self.text.find('\n', self.i)
                end = len(self.text) if end < 0 else end + 1
                line = self.text[self.i:end]
                self.i = end
                compare = line.lstrip('\t') if strip_tabs else line
                if compare.rstrip('\n') == token.text:
                    token.body = ''.join(body)
                    break
                body.append(compare)
            else:
                unparseable('unterminated heredoc')

    def heredoc_token(self, result, pending, depth):
        if result and result[-1].kind == 'word' and result[-1].text.isdecimal() and result[-1].end == self.i:
            result.pop()
        self.i += 2
        tabs = self.text.startswith('-', self.i)
        self.i += int(tabs)
        while self.i < len(self.text) and self.text[self.i] in ' \t':
            self.i += 1
        start = self.i
        token = self.word(depth, delimiter=True)
        if self.i == start:
            unparseable('missing heredoc delimiter')
        token.kind = 'heredoc'
        result.append(token)
        pending.append((token, tabs))

    def redirect_token(self, result):
        if result and result[-1].kind == 'word' and result[-1].text.isdecimal() and result[-1].end == self.i:
            result.pop()
        op = next(op for op in ('<<<', '>>', '<>', '>&', '<&', '>|', '<', '>') if self.text.startswith(op, self.i))
        self.i += len(op)
        result.append(Token('redirect', op))

    def read(self, depth=0, stop=None):
        if depth > 3:
            unparseable('shell nesting exceeds depth 3')
        result, pending, cases = [], [], []
        while self.i < len(self.text):
            c = self.text[self.i]
            if self.text.startswith('\\\n', self.i):
                self.i += 2
                continue
            if c in ' \t\r':
                self.i += 1
                continue
            if c == '#':
                end = self.text.find('\n', self.i)
                self.i = len(self.text) if end < 0 else end
                continue
            if c == '\n':
                self.i += 1
                self.heredoc_bodies(pending)
                pending = []
                result.append(Token('sep', '\n'))
                continue
            if stop and c == stop and not (cases and cases[-1] == 'pattern'):
                self.i += 1
                if pending:
                    unparseable('heredoc missing body')
                return result
            if c in ';&|':
                op = next(op for op in (';;&', ';;', ';&', '&&', '||', '|&', ';', '&', '|') if self.text.startswith(op, self.i))
                self.i += len(op)
                result.append(Token('sep', op))
                if op in (';;', ';&', ';;&') and cases:
                    cases[-1] = 'pattern'
                continue
            if self.text.startswith(('<<',), self.i) and not self.text.startswith('<<<', self.i):
                self.heredoc_token(result, pending, depth)
                continue
            if self.text.startswith(('<(', '>('), self.i):
                prefix = self.text[self.i:self.i+2]
                self.i += 2
                result.append(Token('word', prefix+'...)', nested=[self.read(depth + 1, ')')]))
                continue
            if c in '<>':
                self.redirect_token(result)
                continue
            if c == '(' and not (cases and cases[-1] == 'pattern'):
                self.i += 1
                result.append(Token('group', nested=[self.read(depth + 1, ')')]))
                continue
            if c == ')':
                self.i += 1
                result.append(Token('sep', ')'))
                if cases and cases[-1] == 'pattern':
                    cases[-1] = 'body'
                continue
            # Braces are reserved words only when separate from other text.
            if c in '{}' and (self.i+1 == len(self.text) or self.text[self.i+1].isspace() or self.text[self.i+1] in ';&|'):
                self.i += 1
                result.append(Token('sep', c))
                continue
            if c == '(':
                self.i += 1
                result.append(Token('sep', '('))
                continue
            token = self.word(depth)
            result.append(token)
            if not token.quoted:
                if token.text == 'case':
                    cases.append('header')
                elif token.text == 'in' and cases and cases[-1] == 'header':
                    cases[-1] = 'pattern'
                elif token.text == 'esac' and cases:
                    cases.pop()
        if stop:
            unparseable('unterminated substitution or group')
        if pending:
            unparseable('unterminated heredoc')
        return result


# killguard: end of module
