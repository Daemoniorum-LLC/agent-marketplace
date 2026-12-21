"""Run against local hook code in isolated fictional Git repositories."""
from pathlib import Path
import json, tempfile, subprocess, os
gate=Path(os.environ.get('UNDER_TEST','plugins/sddflow/hooks/gate.sh')).resolve()
cases=[
 ('autonomous','src/app.js','Assumed',False,2),
 ('strict','src/app.js','Review',False,2),
 ('strict','src/app.js',None,True,2),
 ('strict','tests/app.test.js',None,False,0),
 ('strict','plugins/demo/skills/spec/SKILL.md',None,False,2),
 ('strict','docs/intro.md',None,False,0),
 ('learn','src/app.js',None,False,0),
 ('off','src/app.js',None,False,0)]
for mode,path,status,waive,expected in cases:
 with tempfile.TemporaryDirectory() as d:
  root=Path(d)
  env=dict(PATH='/usr/bin:/bin',HOME=d,SDDFLOW_MODE=mode,GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL='/dev/null',LC_ALL='C')
  def git(*args):
   subprocess.run(['git',*args],cwd=root,env=env,capture_output=True,check=True)
  git('init','--template=','-q','-b','main')
  git('-c','user.name=Test','-c','user.email=t@example.invalid','commit','--allow-empty','-qm','base')
  git('checkout','-qb','feat/issue-7-x')
  def save(name,text):
   f=root/name;f.parent.mkdir(exist_ok=True,parents=True);f.write_text(text)
  save(path,'sample\n')
  if status:save('docs/specs/issue-7-x.md',f'# Demo\n\n**Status:** {status}\n')
  save('.git/sddflow/feat-issue-7-x/WAIVERS.md','R10: isolate R1\n'+('R1: example\n' if waive else ''))
  git('add','-A')
  data=dict(hook_event_name='PreToolUse',tool_name='Bash',cwd=d,tool_input={'command':'git commit -m sample'})
  r=subprocess.run(['bash',str(gate)],cwd=d,env=env,text=True,input=json.dumps(data),capture_output=True,timeout=10)
  assert r.returncode==expected,(r.stderr,r.stdout)
  print("ok", cases.index((mode,path,status,waive,expected))+1, "-", mode,path,status or "absent",expected)
