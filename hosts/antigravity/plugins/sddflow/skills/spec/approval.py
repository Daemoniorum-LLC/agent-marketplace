from datetime import date
from hashlib import sha256

import os
from pathlib import Path
import re
import sys

UNAVAILABLE = 'Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'
MISSING = 'S1 evidence is missing or inconsistent. Ask the human lead to approve the matching record or specification and companion before production work.'
PENDING = 'Decision pending. Pause here and ask the human lead this question before continuing.'
SUCCESS = 'Evidence checks passed. Confirm the human decision directly before proceeding.'



def kit_ok():
    base = Path(os.path.abspath(__file__))
    root = base.parents[2]/'methodologies'
    expected = {'ADOPTING.md': [30605, '8887aa1e148ab5f7b98efa6a0e308cfd525f56cab5720e9fef95e9b03f8ae3e2'], 'AGENT-DOCUMENTATION.md': [21158, '9976e529346f897236b936fdf80c8145cdbd70cd61293cc02776550bfbaeba42'], 'AGENT-TDD.md': [29800, '594b401d00f86078134d8e330979fe81165809b71ce7c1d6c9cfe0b1d70b8b68'], 'ARCHITECTURAL-CONSTRAINTS.md': [27617, '21ca521b9654bd70cc2088c47345a8ebf16374fd12838814c746ee8325333749'], 'BEHAVIOR-SCENARIOS.md': [10929, '8178cb718f703f3536dd83fed8ea2f250cdadc2e560db7ba1fc7093cae0f24e3'], 'CODE-REVIEW.md': [29089, '077da5de25131b21076df2d675da03e6ab54d333f4fa8710d7bcf3e4437eefaa'], 'COMPLIANCE-AUDITS.md': [25589, 'f10a760d9ba8d01f8baf9f2bdc485e736baa872a1b13d5bcc148970edd19dc0e'], 'DIAGRAMS.md': [6523, 'a20d488924d8c36fe77ea71e534667f7689d1ff7932038bf870048c2bd27a9c2'], 'DOMAIN-MODELING.md': [10745, '62011f11ec90be84a3f686dd65691e7cd0923f4d3bf793520c1860bbf381a2ba'], 'LIFECYCLE.md': [16997, '2cfd3f9c6bfd5f41fafdc475f67bf895254b2765dce610c410bf0794aa10a0bf'], 'LIVE-E2E-VERIFICATION.md': [19761, '6352bb031b3c06e3e62af8d916d0c305c7510d83a79227ec0e6491eec5422590'], 'MEASUREMENT-INTEGRITY.md': [10807, '1945fb561864374b1a8e63ada9dbe85b621ac1c35099b1df252f4b932488fc83'], 'PROJECT-COORDINATION.md': [6654, '7053ecbad32c8b9df4f7ba09ccba7e7ef4bebcb0415a8ee6d41cc696b4c840f4'], 'QUALITY-ATTRIBUTES.md': [27219, '1f0da97ff0222e0e212440c800f82688d110abae60869c3d3535e9790dd334e6'], 'SECURITY.md': [20588, '6b266f02185cdfcdcb22642b8035d38b86f6cbd96758394d089886174f70b9c9'], 'SPEC-DRIVEN-DEVELOPMENT.md': [15914, 'cd6f87e1ee816cd0ca859c8f5f341549d9f3d882fe884b152bf2b4e3e5604d26'], 'SPEC-FORMATTING.md': [36354, '15b2e6db70550b6041484e8bc050d3978319f055cafcf4d3b1c4e1c79457d350'], 'UI-UX-DESIGN.md': [27157, '811fdc7f8c684bc104a3e0703ba9fd60b8418c4af3a34949e330588635a8fd5e'], 'index.md': [25853, 'b3384756a262fcd6b75bf6965961e7172059430235384888927b20821121d90e']}
    if base.resolve() != base or root.resolve() != root:
        return False
    seen = set()
    for path in root.iterdir():
        if path.name not in expected or path.name in seen:
            return False
        size, checksum = expected[path.name]
        info = path.lstat()
        if info.st_mode & 0o170111 != 0o100000 or not info.st_mode & 0o444 or info.st_nlink != 1 or info.st_size != size:
            return False
        with path.open('rb') as stream:
            data = stream.read(size+1)
        if len(data) != size or sha256(data).hexdigest() != checksum:
            return False
        seen.add(path.name)
    return seen == expected.keys()

def visible(text):
    # Keep line numbers, but never treat examples or hidden comments as evidence.
    result = []
    marker = ''
    for line in text.splitlines():
        if marker:
            if re.fullmatch(r' {0,3}'+re.escape(marker[0])+'{'+str(len(marker))+r',}\s*', line):
                marker = ''
            result.append('')
        elif match := re.match(r' {0,3}(`{3,}|~{3,})', line):
            marker = match[1]
            result.append('')
        else:
            result.append(line)
    return '\n'.join(result)


def fields(text, key):
    return [line for line in text.splitlines() if re.match(
        r'^\s*[*_]*'+re.escape(key)+r'[*_]*\s*:', line, re.I)]



def one(text, key):
    hits = fields(text, key)
    if len(hits) != 1 or hits[0] not in text.splitlines()[:30]:
        return ''
    prefix = '**'+key+':** '
    return hits[0][len(prefix):] if hits[0].startswith(prefix) else ''


def decisions(lines):
    if lines.count('## Decisions') != 1:
        return 'invalid'
    start = lines.index('## Decisions')
    n = 1
    waiting = False
    inside = False
    for i, line in enumerate(lines):
        if i == start:
            inside = True
            continue
        if line.startswith('## '):
            inside = False
        if not line.strip():
            continue
        if not inside:
            if re.match(r'\s*[QA]\d+[.:]', line):
                return 'invalid'
            continue
        if not waiting and re.fullmatch(fr'Q{n}\. [^?]+\? Recommend [^?]+', line):
            waiting = True
        elif waiting and line.startswith(f'A{n}. Decided — ') and re.search(r'\w', line.split(' — ', 1)[1]) and not re.match(
                r'\W*(assumed|pending|open|tbd|unanswered|unknown|deferred|todo|unresolved|awaiting|not yet)\b',
                line.split(' — ', 1)[1], re.I):
            n += 1
            waiting = False
        else:
            return 'invalid'
    return 'pending' if waiting else 'complete'


def require(condition):
    if not condition:
        raise ValueError()


def required(text, name):
    value = one(text, name)
    require(re.search(r'\w', value) and not re.search(
        r'(?i)^(?:none supplied|tbd|todo|pending|unknown|assumed|awaiting|placeholder|<)', value))
    return value


def assigned(profile):
    if not profile:
        return 'the human project lead'
    names = re.findall(r'(?m)^Who gives the sign-offs in LIFECYCLE.md: (.+)$', profile)
    require(len(names) == 1)
    delegates = [line for line in profile.splitlines() if re.match(
        r'(?i)^\s*Delegates.*\bS1\b', line)]
    if delegates:
        require(len(delegates) == 1 and delegates[0].startswith('Delegates (optional): S1 -> '))
        return delegates[0].split(' -> ', 1)[1]
    return names[0].split(',', 1)[0]


def approval(value, lead):
    match = re.fullmatch(r'Approved \((\d{4}-\d\d-\d\d), by (.+)\)', value)
    require(match and match[2] == lead and date.fromisoformat(match[1]) <= date.today())
    return value


def minor(spec, version, paths):
    for key in ('Risk', 'Affected data', 'Quality', 'Verification', 'Nearest unaffected test',
                'Rollback', 'Checklist', 'Intent'):
        required(spec, key)
    require(one(spec, 'Approved intent') == version+' — '+one(spec, 'Intent'))
    require(one(spec, 'Screen') == 'Localized, reversible, unchanged contracts, no Critical triggers')
    scope = required(spec, 'Scope')
    require(re.fullmatch(r'[\w./-]+', scope) and '..' not in scope)
    require(not re.search(r'(?ix)(^|/)(\.|dependencies|requirements|security|auth|login|token|'
                          r'build|deploy|ci\b|config|docker|makefile|cargo|go\.|pom\.|package|'
                          r'pyproject|setup\.|hooks/|skills/|agents/|prompts/)|lock$|\.ya?ml$', scope))
    require(all(path == scope for path in paths))
    return 'Minor'


def evaluate(raw, companion, log, filename, profile, paths, prior):
    spec = visible(raw)
    for text in (spec, companion or "", log or "", profile):
        require('<!--' not in text and not re.search(
            r'(?im)\b(withdrawn|revoked|rescinded)\b|^\s*[-*+]\s+\[ \]|^\s*S1:\s*', text))
    if companion and ('## Decisions' in companion or re.search(r'(?m)^\s*[QA]\d+[.:]', companion)):
        require(decisions(visible(companion).splitlines()) == 'complete')
    state = decisions(spec.splitlines())
    if state == 'pending':
        return PENDING
    require(state == 'complete')
    version = required(spec, 'Version')
    require(re.fullmatch(r'\d+\.\d+\.\d+', version))
    level = required(spec, 'Review level')
    require(level in ('Minor', 'Standard', 'Critical'))
    lead = assigned(profile)
    require(re.fullmatch(r"[\w .'-]+", lead) and lead.lower() not in ('none','agent','unknown','tbd'))
    require(required(spec, 'Human lead') == lead)
    require(re.fullmatch(r'[\w.-]+', required(spec, 'Record ID')))
    for key in ('Scope', 'Reason', 'Criteria'):
        required(spec, key)
    status = one(spec, 'Status')
    if level == 'Minor':
        require(companion is None and log is None)
        approval(status, lead)
        if prior and one(prior, 'Review level') == 'Minor' and one(prior, 'Status').startswith('Approved ('):
            require(one(prior, 'Record ID') == one(spec, 'Record ID'))
            if prior.partition('## Findings')[0].rstrip() != spec.partition('## Findings')[0].rstrip():
                require(one(prior, 'Version') != version)
        return minor(spec, version, paths)
    if re.fullmatch(r'[\w./-]+', one(spec, 'Scope')):
        require(all(p == one(spec, 'Scope') for p in paths))
    require(companion and one(companion, 'Companion to') == filename+', version '+version)
    if fields(companion, 'Version'):
        require(one(companion, 'Version') == version)
    states = [status]
    if fields(companion, 'Status'):
        states.append(one(companion, 'Status'))
    if log is None:
        require(len(set(states)) == 1)
        approval(status, lead)
    else:
        approved = approval(required(log, 'Status'), lead)
        pending = {'Review · S1 pending', 'Review, S1 pending', 'Review pending', 'Awaiting approval'}
        require(all(s == approved or s in pending for s in states))
        binding = ['**Version:** '+version, '**Status:** '+approved]
        if any(s in pending for s in states):
            binding.append('**Supersedes:** Pending S1 in both reviewed documents')
        for key, name, content in (('Primary', filename, raw),
                                   ('Companion', filename[:-3]+'-human.md', companion)):
            binding.append('**'+key+':** '+name+' '+sha256(content.encode()).hexdigest())
        require(log.splitlines() == binding)
    return level


def read(path):
    if path.is_symlink():
        raise ValueError()
    return path.read_bytes().decode() if path.exists() else None


def main(args):
    if not kit_ok():
        return 2
    if args == ['--kit']:
        return 0
    selected = args[0] == '--selected'
    if selected:
        # Shell here strings add exactly one LF, even for empty input.
        raw, human, log, profile, changes, prior = [
            os.fdopen(fd, 'rb').read()[:-1].decode() for fd in range(3, 9)]
        filename = args[1]
        human = human if 'h' in args[2] else None
        log = log if 'l' in args[2] else None
        paths = changes.splitlines()
    else:
        path = Path(args[0]).absolute()
        filename = path.name
        raw = read(path)
        human = read(path.with_name(path.stem+'-human.md'))
        log = read(path.with_name(path.stem+'-decisions.md'))
        profile = read(path.parents[2 if path.parent.parent.name == 'docs' else 1]/'docs/PROFILE.md') or ''
        paths = []
        prior = None
    try:
        level = evaluate(raw or '', human, log, filename, profile, paths, prior)
    except ValueError:
        level = MISSING
    if '--waiting' in args:
        print('waiting' if level == PENDING else 'not-waiting')
        return 0
    ok = level in ('Minor','Standard','Critical')
    print((level if selected else SUCCESS) if ok else level)
    return int(not ok)


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
