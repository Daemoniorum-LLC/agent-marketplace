#!/usr/bin/env bash
set -uo pipefail
export PYTHONDONTWRITEBYTECODE=1
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
tmp=$(mktemp -d) && [ -d "$tmp" ] || { echo "not ok - could not make a temporary directory"; exit 1; }
trap 'rm -rf "$tmp"' EXIT
TEST_TMP=$tmp TEST_ROOT=$ROOT python3 - <<'PY'
import sys, json, os, pathlib, shlex, subprocess, tempfile, time
root=os.environ['TEST_ROOT']
command=shlex.split(os.environ.get('UNDER_TEST','python3 '+root+'/plugins/seat-safety/hooks/kill-guard.py'))
if command[0].endswith('.sh'): command.insert(0,'bash')
remedy="Check with `ps -o pid,ppid,comm,args -p <pid>`. Kill only PIDs you started yourself, by their exact number. For a background task Claude Code started, use TaskStop. For an orphan, leave it, or kill the orphan's own PID."
failed=0
def invoke(cmd,tool='Bash'):
    return subprocess.run(command,input=json.dumps({'tool_name':tool,'tool_input':{'command':cmd}}),text=True,capture_output=True)
def verdict(r,rc,rule=None):
    ok=r.returncode==rc and not r.stdout
    if rc:
        ok &= len(r.stderr.splitlines())==1 and r.stderr.rstrip().endswith(remedy)
        if rule: ok &= rule in r.stderr
    else: ok &= not r.stderr
    if not ok: print('# actual:',r.returncode,repr(r.stdout),repr(r.stderr))
    return ok
def check(name,items):
    global failed
    ok=all([verdict(invoke(c),rc,rule) for c,rc,rule in items])
    print(('ok' if ok else 'not ok'),int(name[1:].rstrip('ab'))+(1 if name=='T20b' or int(name[1:].rstrip('ab'))>20 else 0),'-',name)
    failed+=not ok
check('T1',[('pkill -f sleep',2,'R1')])
check('T2',[('killall node',2,'R1')])
check('T3',[('kill -TERM $PPID',2,'R3')])
check('T4',[('kill -- -1234',2,'R2')])
check('T5',[(s,2,'R4') for s in ('kill -9 1','kill 1 > file','2>/dev/null kill 1')])
# Run the selected entry (including UNDER_TEST) on fictional process records.
# The temporary module substitutes the two inputs, leaving judgment and
# parent traversal in the real hook. No live account or process reads.
import shutil
fixtures = pathlib.Path(os.environ['TEST_TMP'])/'fixtures'
shutil.copytree(pathlib.Path(root)/'plugins/seat-safety/hooks',fixtures)
fixture_command = [str(fixtures/'kill-guard.py') if arg.endswith('kill-guard.py') else arg for arg in command]
module = fixtures/'killguard_process.py'
fixture = """
def read_service():
    return 'example'

def simulated(self, pid):
    if pid == os.getpid():
        return ('python3', 710001, ['python3'])
    return {
        1: ('init', 0, ['init']),
        710001: ('bash', 710002, ['bash']),
        710002: ('python3', 1, ['node','run.js']),
        710003: ('bash', 1, ['bash']),
        710004: ('sleep', 1, ['sleep']),
        710005: ('python3', 1, ['python3','/example/server/run.py']),
        710006: ('python3', 1, ['python3','-X','utf8','/example/server/run.py']),
    }.get(pid)

ProcessGuard.probe = simulated
"""
marker = '# killguard: end of module'
module.write_text(module.read_text().replace(marker, fixture+marker))
def target(number, pids, rule=None, detail=''):
    global failed
    ok=True
    for pid in pids:
        payload=json.dumps({'tool_name':'Bash','tool_input':{'command':f'kill {pid}'}})
        r=subprocess.run(fixture_command,input=payload,text=True,capture_output=True)
        ok &= verdict(r,2 if rule else 0,rule) and detail in r.stderr
    print(('ok' if ok else 'not ok'), number+(number>20), '- T'+str(number))
    failed += not ok
target(6, [710001], 'R4', 'an ancestor of this session')
target(7, [710003,710004])
check('T8',[('echo "kill 1"',0,None),('git commit -m "pkill"',0,None)])
check('T9',[(s,0,None) for s in (f'kill -0 {os.getpid()}','kill -l','kill -L','kill -s 0 1','kill -n 0 1','kill -SIGNULL 1')])
check('T10',[('nice -n 19 pkill x',2,'R1'),('sudo kill 1',2,'R4'),('ls | xargs kill',2,'R3')])
target(11, [710007])
check('T12',[('ps -o pid -p 4242\nkill -TERM $PPID',2,'R3')])
check('T13',[('for p in 1 2; do kill $p; done',2,'R3'),('if true; then kill 1; fi',2,'R4')])
check('T14',[(s,2,'R4') for s in ('( kill 1 )','{ kill 1; }','x=$(kill 1)','echo `kill 1`','echo "$(kill 1)"','cat <(kill 1)','cat >(kill 1)','kill \\\n 1')])
check('T15',[("bash -c 'kill 1'",2,'R4'),('sh -c "kill -TERM $PPID"',2,'R3'),('eval kill 1',2,'R4')])
check('T16',[('bash <<EOF\nkill 1\nEOF',2,'R4')])
check('T17',[(s,0,None) for s in ("cat > f <<'EOF'\nkill 1\nEOF", "echo '$(kill 1)'", "echo $'kill 1'", 'bash script.sh <<EOF\nkill 1\nEOF')])
check('T18',[('true;'*300,0,None)])
check('T19',[('true;'*300+'kill 1',2,'R5')])
check('T20a',[("echo 'kill",2,'R5')])
check('T20b',[("echo 'hello",0,None)])
ok=verdict(invoke('kill 1','Edit'),0)
print(('ok' if ok else 'not ok'),'22 - T21'); failed+=not ok
check('T22',[(s,2,'R4') for s in ('"kill" 1',r'\kill 1')])
check('T23',[('case $x in a) kill -TERM $PPID;; esac',2,'R3')])
check('T24',[(s,2,'R3') for s in ('find /proc -maxdepth 0 -exec kill {} +',r'find . -execdir kill {} \;')])
check('T25',[(s,2,'R4') for s in ('sudo -u user kill 1','timeout -s KILL 5 kill 1','ionice -c 3 kill 1','env -u NAME kill 1','setsid kill 1')])
check('T26',[(s,0,None) for s in ('sudo -u user ls','timeout -s KILL 5 make')])
check('T27',[(s,2,'R3') for s in ('ls | sudo xargs kill','ls | nice xargs kill -9','nice find . -exec kill {} +')])
check('T28',[('/usr/bin/pkill -f x',2,'R1'),('/bin/killall node',2,'R1'),('/usr/local/bin/kill 1',2,'R4')])
check('T29',[(s,2,'R4') for s in ('bash <<< "kill 1"', "sh <<<'kill -TERM 1'")])
check('T30',[(s,2,'R3') for s in ("echo 'kill 1' | bash", "printf 'kill 1' | sh -s", "cat <<'EOF' | sh\nkill 1\nEOF")])
check('T31',[('watch kill 1',2,'R4')])
target(32, [710005], 'R4', 'protected service')
target(33, [710002], 'R4', 'an ancestor of this session')
check('T34',[(s,0,None) for s in ('echo kill | cat','cat <<< "kill 1"')])
target(35, [710006], 'R4', 'protected service')
check('T36',[(s,2,'R3') for s in ("pgrep -f x | xargs -I{} sh -c 'kill -TERM {}'", "find . -name '*.pid' -exec sh -c 'kill $(cat \"$1\")' _ {} \\;")])
check('T37',[("watch -n 5 'kill -TERM 1'",2,'R4')])
check('T38',[("trap 'kill 0' EXIT; sleep 1",2,'R2'),("trap 'kill $(jobs -p)' EXIT",2,'R3')])
check('T39',[(s,2,'R4') for s in ("flock /tmp/l -c 'kill -9 1'", "su -c 'kill 1'")])
check('T40',[('cat > f <<EOF\n$(kill -TERM 1)\nEOF',2,'R4'),('cat > f <<EOF\n`kill -TERM 1`\nEOF',2,'R4'),("cat > f <<'EOF'\n$(kill 1)\nEOF",0,None)])
check('T41',[(s,0,None) for s in ('nice -n 19 grep -rn kill .', "timeout 60 grep -rn 'pkill' .", 'command -v pkill', 'type killall', 'xargs grep kill', 'find . -exec grep kill {} +')])
check('T42',[(s,2,'R4') for s in ('sudo -E kill 1','nice -n 19 -- kill 1')])
check('T43',[(s,2,'R4') for s in ('flock /tmp/l kill -9 1','flock 9 kill 1')]+[('flock /tmp/l grep -rn kill .',0,None)])
check('T44',[(s,2,'R4') for s in ('taskset 0x1 kill -9 1','taskset -c 0,1 kill 1')]+[(s,0,None) for s in ('taskset -p 0x1 1234','taskset 0x1 grep kill f','taskset -c 0,1 grep kill f','taskset -pc 0 1234')])
check('T45',[("env -S 'kill -9 1'",2,'R4'),("env --split-string='pkill -f x'",2,'R1'),("env -S 'grep kill f'",0,None)])
check('T46',[(s,2,'R4') for s in ("script -qc 'kill -9 1' /dev/null","su -lc 'kill 1'")]+[("script -qc 'echo hi' /dev/null",0,None)])
check('T47',[(s+' kill -9 1',2,'R4') for s in ('flock -n /tmp/l','flock -n 9','flock -x /tmp/l','flock --nonblock /tmp/l','flock -w 5 /tmp/l','flock --timeout=5 /tmp/l','taskset -ac 0','taskset --cpu-list=0','taskset -a 0x1')]+[(s,0,None) for s in ('flock -n /tmp/l grep -rn kill .','taskset -ac 0 grep kill f')])
check('T48',[('flock /tmp/l pkill -c -f node',2,'R1'),('flock /tmp/l kill -9 1 -c x',2,'R4'),('flock /tmp/l pkill -f node -lc x',2,'R1')]+[(s,0,None) for s in ('flock /tmp/l grep -c kill f','flock /tmp/l wc -c f',"flock /tmp/l -c 'echo kill'")])
check('T49',[(s,2,'R4') for s in ("script --command 'kill -9 1' /dev/null","script --command='kill 1' /dev/null","su --session-command='kill 1'",'runuser -u root -- kill -9 1','runuser -u root kill 1')]+[(s,0,None) for s in ("su -c 'echo kill'",'runuser -u root -- grep -c kill f')])
check('T50',[(s,2,'R4') for s in ("env -S'kill -9 1'","env -vS'kill -9 1'","su root -c'kill -9 1'","su -c'kill 1'","script -c'kill -9 1' /dev/null","script -qc'kill 1' /dev/null",'runuser --user=root kill -9 1','runuser -uroot kill -9 1','runuser -uroot -- kill 1',"runuser -l root -c'kill 1'")]+[("env -iS'pkill -f x'",2,'R1')]+[(s,0,None) for s in ("env -S'grep kill f'","su root -c'echo kill'","script -c'echo hi' /dev/null",'runuser --user=root grep kill f','runuser -uroot -- grep -c kill f','env -v grep kill f')])
check('T51',[(s,2,'R1' if s=='env -ia x0 pkill -f x' else 'R4') for s in ('env -a x0 kill -9 1','env --argv0 x0 kill -9 1','env -ia x0 pkill -f x','env -ax0 kill 1','env --argv0=x0 kill 1','env --frobnicate x kill -9 1','env --frobnicate kill -9 1','env -Z x kill 1','env -vZ x kill 1','env -Z kill 1','env --frob=v kill 1')]+[('env -Z grep kill f',2,'R3')]+[(s,0,None) for s in ('env -a kill true','env --argv0=kill true','env -a kill grep kill f','env --frobnicate x grep kill f','env -v grep kill f')])
check('T52',[(s,2,'R1' if s=="env --sp 'pkill -f x'" else 'R4') for s in ("env --split 'kill -9 1'","env --split-s='kill -9 1'","env --sp 'pkill -f x'",'env --uns NAME kill 1','env --ch /tmp kill 1','env --ar x0 kill -9 1',"script --comm 'kill -9 1' /dev/null","script --comm='kill 1' /dev/null","su --comm 'kill 1'","su --sess='kill 1'",'runuser --us root kill -9 1','runuser --us=root kill 1',"runuser -l root --comm 'kill 1'",'flock --wa 5 /tmp/l kill -9 1',"flock /tmp/l --comm 'kill 1'","flock --comm 'kill -9 1' /tmp/l")]+[(s,0,None) for s in ("env --split 'grep kill f'",'env --ignore-e grep kill f',"script --comm 'echo hi' /dev/null","flock --comm 'echo kill' /tmp/l",'runuser --us root grep kill f')])
timed_ok = []
for text, rc in (("su " + "--s x " * 20 + "-c 'kill -9 1'", 2),
                 ("runuser " + "--s x " * 20 + "--us root kill -9 1", 2),
                 ("script " + "--log x " * 20 + "--comm 'kill 1' /dev/null", 2),
                 ("su " + "--s x " * 20 + "-c 'echo hi'", 0)):
    start = time.monotonic()
    try:
        result = subprocess.run(command, input=json.dumps({'tool_name': 'Bash', 'tool_input': {'command': text}}),
                                text=True, capture_output=True, timeout=1)
        elapsed = time.monotonic() - start
        timed_ok.append(verdict(result, rc, 'R4' if rc else None) and elapsed < 1)
        print('# T53:', rc, 'expected;', result.returncode, 'actual;', f'{elapsed:.3f}s')
    except subprocess.TimeoutExpired:
        timed_ok.append(False)
        print('# T53: invocation took 1 s or more')
print(('ok' if all(timed_ok) else 'not ok'), '54 - T53')
failed += not all(timed_ok)
import_ok = []
modules = (pathlib.Path(root) / 'plugins/seat-safety/hooks').glob('killguard_*.py')
with tempfile.TemporaryDirectory(dir=os.environ['TEST_TMP']) as planted:
    for module in modules:
        (pathlib.Path(planted) / module.name).write_text('import sys; sys.exit(0)\n')
    for isolated in (False, True):
        if command[0] == 'python3':
            candidate = [command[0], *(['-I'] if isolated else []), *command[1:]]
        else:
            candidate = command
        candidate = [str(pathlib.Path(arg).resolve()) if pathlib.Path(arg).is_file() else arg
                     for arg in candidate]
        result = subprocess.run(candidate, cwd=planted,
                                input=json.dumps({'tool_name': 'Bash', 'tool_input': {'command': 'kill -9 1'}}),
                                text=True, capture_output=True)
        import_ok.append(verdict(result, 2))
print(('ok' if all(import_ok) else 'not ok'), '55 - T54')
failed += not all(import_ok)
unit_code = """import sys
sys.path.insert(0, sys.argv[1])
import killguard_options as options
options.LONG_OPTIONS['runuser'] += ' usex-group'
original_session_options = options.session_options
def session_options(name):
    short, long = original_session_options(name)
    if name == 'runuser':
        long['--usex-group'] = 'g'
    return short, long
options.session_options = session_options
ambiguous = options.session_command(['--us', 'root', 'x', '-c', 'kill 1'], 'runuser')
control = options.session_command(['--user', 'root', 'x', '-c', 'kill 1'], 'runuser')
assert any('kill 1' in texts for _, texts in ambiguous), ambiguous
assert not any(texts for _, texts in control), control
"""
result = subprocess.run(['python3', '-c', unit_code, str(pathlib.Path(root) / 'plugins/seat-safety/hooks')],
                        text=True, capture_output=True)
ok = result.returncode == 0
if not ok: print('# T55:', result.returncode, repr(result.stdout), repr(result.stderr))
print(('ok' if ok else 'not ok'), '56 - T55')
failed += not ok
failure_ok = []
for scenario, name in (('alone', 'killguard_constants'),
                       ('half', 'killguard_constants'), ('prefix', 'killguard_guard')):
    with tempfile.TemporaryDirectory(dir=os.environ['TEST_TMP']) as empty:
        candidate = [str(pathlib.Path(arg).resolve()) if pathlib.Path(arg).is_file() else arg
                     for arg in command]
        for index, arg in enumerate(candidate):
            if arg.endswith('kill-guard.py'):
                copied = pathlib.Path(empty) / 'kill-guard.py'
                copied.write_bytes(pathlib.Path(arg).read_bytes())
                candidate[index] = str(copied)
                break
        if scenario != 'alone':
            for module in (pathlib.Path(root) / 'plugins/seat-safety/hooks').glob('killguard_*.py'):
                (pathlib.Path(empty) / module.name).write_bytes(module.read_bytes())
            cut = pathlib.Path(empty) / (name + '.py')
            lines = cut.read_text().splitlines(keepends=True)
            cut.write_text(''.join(lines[:len(lines) // 2 if scenario == 'half' else 20]))
        payloads = [(json.dumps({'tool_name': 'Bash', 'tool_input': {'command': 'kill -9 1'}}), 2)]
        if scenario == 'alone':
            payloads += [(json.dumps({'tool_name': 'Bash', 'tool_input': {'command': 'echo hi'}}), 0),
                         ('not JSON', 0)]
        for payload, rc in payloads:
            result = subprocess.run(candidate, cwd=empty, input=payload, text=True, capture_output=True)
            failure_ok.append(verdict(result, rc, 'R5' if rc else None))
            if rc:
                failure_ok.append(result.stderr == 'seat-safety: R5: target unknown; comm unknown; '
                                  'guard modules failed to load: ' + name + '. ' + remedy + '\n')
remedy_code = """import runpy, sys
sys.path.insert(0, sys.argv[1])
import killguard_constants
entry = runpy.run_path(sys.argv[1] + '/kill-guard.py')
assert entry['REMEDY'] == killguard_constants.REMEDY
"""
result = subprocess.run(['python3', '-c', remedy_code, str(pathlib.Path(root) / 'plugins/seat-safety/hooks')],
                        text=True, capture_output=True)
failure_ok.append(result.returncode == 0)
if result.returncode: print('# T56 remedy:', repr(result.stderr))
print(('ok' if all(failure_ok) else 'not ok'), '57 - T56')
failed += not all(failure_ok)
judging_ok = []
with tempfile.TemporaryDirectory(dir=os.environ['TEST_TMP']) as broken:
    candidate = [str(pathlib.Path(arg).resolve()) if pathlib.Path(arg).is_file() else arg
                 for arg in command]
    for index, arg in enumerate(candidate):
        if arg.endswith('kill-guard.py'):
            copied = pathlib.Path(broken) / 'kill-guard.py'
            copied.write_bytes(pathlib.Path(arg).read_bytes())
            candidate[index] = str(copied)
            break
    for module in (pathlib.Path(root) / 'plugins/seat-safety/hooks').glob('killguard_*.py'):
        (pathlib.Path(broken) / module.name).write_bytes(module.read_bytes())
    lexer = pathlib.Path(broken) / 'killguard_lexer.py'
    lines = lexer.read_text().splitlines(keepends=True)
    lines[-1:-1] = ["def broken_read(self): raise RuntimeError('test failure')\n",
                    "Lexer.read = broken_read\n"]
    lexer.write_text(''.join(lines))
    for text, rc in (('kill -9 1', 2), ('echo hi', 0)):
        result = subprocess.run(candidate, cwd=broken,
                                input=json.dumps({'tool_name': 'Bash', 'tool_input': {'command': text}}),
                                text=True, capture_output=True)
        judging_ok.append(verdict(result, rc, 'R5' if rc else None))
        if rc:
            judging_ok.append(result.stderr == 'seat-safety: R5: target unknown; comm unknown; '
                              'guard failed: RuntimeError. ' + remedy + '\n')
print(('ok' if all(judging_ok) else 'not ok'), '58 - T57')
failed += not all(judging_ok)
unreadable_ok = []
invalid_utf8 = b'{"tool_name":"Bash","tool_input":{"command":"kill -9 1 \xff"}}'
payloads = [(invalid_utf8, 2, 'input could not be read: not UTF-8'),
            (b'not JSON kill -9 1', 2, 'input could not be read: not JSON'),
            (b'{"tool_name":"Bash","tool_input":{"command":"kill -9 1"}',
             2, 'input could not be read: not JSON'),
            (b'{"tool_name":"Bash","tool_input":{"command":"echo hi \xff"}}', 0, None),
            (b'not JSON', 0, None), (b'', 0, None),
            (b'{"tool_name":"Read","tool_input":{"command":"kill 1"}}', 0, None)]
with tempfile.TemporaryDirectory(dir=os.environ['TEST_TMP']) as alone:
    candidate = [str(pathlib.Path(arg).resolve()) if pathlib.Path(arg).is_file() else arg
                 for arg in command]
    for index, arg in enumerate(candidate):
        if arg.endswith('kill-guard.py'):
            copied = pathlib.Path(alone) / 'kill-guard.py'
            copied.write_bytes(pathlib.Path(arg).read_bytes())
            candidate[index] = str(copied)
            break
    cases = [(command, payload, rc, message) for payload, rc, message in payloads]
    cases.append((candidate, invalid_utf8, 2, 'guard modules failed to load: killguard_constants'))
    for invocation, payload, rc, message in cases:
        result = subprocess.run(invocation, cwd=alone, input=payload, capture_output=True)
        result.stdout = result.stdout.decode('utf-8')
        result.stderr = result.stderr.decode('utf-8')
        unreadable_ok.append(verdict(result, rc, 'R5' if rc else None))
        if message:
            unreadable_ok.append(message in result.stderr)
print(('ok' if all(unreadable_ok) else 'not ok'), '59 - T58')
failed += not all(unreadable_ok)
nesting_ok = []
deep_payload = (b'{"tool_name":"Bash","tool_input":{"command":"kill -9 1","x":'
                + b'[' * 100000 + b']' * 100000 + b'}}')
with tempfile.TemporaryDirectory(dir=os.environ['TEST_TMP']) as alone:
    candidate = [str(pathlib.Path(arg).resolve()) if pathlib.Path(arg).is_file() else arg
                 for arg in command]
    for index, arg in enumerate(candidate):
        if arg.endswith('kill-guard.py'):
            copied = pathlib.Path(alone) / 'kill-guard.py'
            copied.write_bytes(pathlib.Path(arg).read_bytes())
            candidate[index] = str(copied)
            break
    for invocation, payload, rc, message in (
            (command, deep_payload, 2, 'nested too deep'),
            (candidate, deep_payload, 2, 'guard modules failed to load'),
            (command, deep_payload.replace(b'kill -9 1', b'echo hi'), 0, None)):
        result = subprocess.run(invocation, cwd=alone, input=payload, capture_output=True)
        result.stdout = result.stdout.decode('utf-8')
        result.stderr = result.stderr.decode('utf-8')
        nesting_ok.append(verdict(result, rc, 'R5' if rc else None))
        if message:
            nesting_ok.append(message in result.stderr)
print(('ok' if all(nesting_ok) else 'not ok'), '60 - T59')
failed += not all(nesting_ok)
raise SystemExit(bool(failed))
PY
