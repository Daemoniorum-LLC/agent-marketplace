import os
import re
import subprocess
from killguard_profile import read_service
from killguard_constants import ALWAYS, ANCESTRAL, KILLS, refuse, unparseable

class ProcessGuard:
    def reviewed_service(self):
        if not hasattr(self, '_service'):
            self._service = read_service()
        return self._service

    def probe(self, pid):
        if pid in self.processes:
            return self.processes[pid]
        try:
            result = subprocess.run(['ps', '-o', 'comm=,ppid=,args=', '-p', str(pid)], capture_output=True, text=True)
        except OSError:
            refuse('R3', pid, detail='could not check')
        if result.returncode == 1 and not result.stdout.strip() and not result.stderr:
            info = None
        elif result.returncode:
            refuse('R3', pid, detail='could not check')
        else:
            try:
                match = re.fullmatch(r'(.*?)\s+(\d+)\s+(.*)', result.stdout.strip())
                if not match:
                    raise ValueError('unreadable process identity')
                comm, parent, args = match.groups()
                info = comm.strip(), int(parent), args.split()
            except ValueError:
                refuse('R3', pid, detail='could not check')
        self.processes[pid] = info
        return info

    def is_ancestor(self, target):
        if self.ancestors is None:
            self.ancestors = set()
            pid = os.getpid()
            while pid and pid not in self.ancestors:
                self.ancestors.add(pid)
                info = self.probe(pid)
                if info is None:
                    refuse('R3', pid, detail='could not check ancestor chain')
                pid = info[1]
        return target in self.ancestors

    def kill(self, args):
        targets, options, signal_seen, i = [], True, False, 0
        while i < len(args):
            arg = args[i]
            i += 1
            if options and arg == '--':
                options = False
            elif options and arg in ('-l', '-L', '-0', '-SIGNULL'):
                return
            elif options and arg in ('-s', '-n', '--signal'):
                if i == len(args):
                    unparseable('missing signal')
                if args[i] in ('0', 'SIGNULL'):
                    return
                signal_seen = True
                i += 1
            elif options and arg.startswith('--signal='):
                if arg.split('=', 1)[1] in ('0', 'SIGNULL'):
                    return
                signal_seen = True
            elif options and not signal_seen and re.fullmatch(r'-(?:[A-Za-z]+|[0-9]+)', arg):
                signal_seen = True
            else:
                targets.append(arg)
        if len(targets) > 64:
            unparseable('more than 64 targets')
        for target in targets:
            if target.startswith('-') or re.fullmatch(r'0+', target):
                refuse('R2', target, detail='process group or every process')
            if not re.fullmatch(r'[0-9]+', target):
                refuse('R3', target, detail='target is not a decimal literal')
            pid = int(target)
            if pid == 1:
                refuse('R4', target, detail='protected target')
            service = self.reviewed_service()
            if service is None:
                refuse('R3', target, detail='Protected service names and paths come from the reviewed local profile. '
                       'If the profile is missing, stop and restore it before continuing.')
            info = self.probe(pid)
            if info is None:
                continue
            comm, _, argv = info
            names = {comm}
            if argv:
                executable = os.path.basename(argv[0])
                names.add(executable)
                if executable in {'node', 'python', 'python3', 'tsx', 'deno', 'bun'} and len(argv) > 1:
                    script = next((arg for arg in argv[1:] if not arg.startswith('-')), None)
                    if script:
                        names.add(os.path.basename(script))
            if (any(n.startswith(service) for n in names)
                    or any(service in arg.split('/') or os.path.basename(arg).startswith(service)
                           for arg in argv)):
                refuse('R4', target, 'protected service', 'protected target')
            if names & ALWAYS or any(n.startswith(('gdm', 'gnome-')) for n in names):
                refuse('R4', target, comm, 'protected target; names ' + ', '.join(sorted(names)))
            if names & ANCESTRAL and self.is_ancestor(pid):
                refuse('R4', target, comm, 'an ancestor of this session; names ' + ', '.join(sorted(names)))

    def judge(self):
        for candidates, dynamic in self.commands:
            for words in candidates:
                self.judge_reading(words, dynamic)

    def judge_reading(self, words, dynamic):
        if not words:
            return
        normalized = [os.path.basename(w) for w in words]
        word, args = normalized[0], words[1:]
        if dynamic and word in KILLS:
            refuse('R3', word, detail='targets come from xargs or find')
        if word in ('pkill', 'killall'):
            refuse('R1', word, detail='name-based signal')
        if word == 'kill':
            self.kill(args)


# killguard: end of module
