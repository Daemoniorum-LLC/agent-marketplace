"""Offline package controls, run with Python from the repository root."""
from hashlib import sha256
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from time import monotonic

ROOT = Path.cwd()
SOURCE = Path("plugins/sddflow")
KIT = json.loads(Path("release/kit.json").read_text())
PACKAGES = [SOURCE, Path("hosts/codex")/SOURCE, Path("hosts/antigravity")/SOURCE]


def inventory(root):
    return {str(p.relative_to(root)): (p.stat().st_mode, sha256(p.read_bytes()).hexdigest())
            for p in root.rglob("*") if p.is_file()}


def verify_kit(root):
    files = {p.name: [p.stat().st_size, sha256(p.read_bytes()).hexdigest()] for p in root.iterdir()}
    assert files == KIT and len(files) == 19 and sum(n for n, _ in files.values()) == 399359


def probe(package, project, env, defect):
    payload = json.dumps(dict(hook_event_name="PreToolUse", tool_name="Bash",
                              cwd=str(project), tool_input=dict(command="git commit -m check")))
    for mode in ("strict", "autonomous", "learn", "off"):
        start = monotonic()
        r = subprocess.run(["bash", package/"hooks/gate.sh"], input=payload, cwd=project,
                           env=dict(env, SDDFLOW_MODE=mode), text=True,
                           capture_output=True, timeout=10)
        elapsed = monotonic()-start
        assert elapsed < 10
        assert r.returncode == (2 if mode in ("strict", "autonomous") else 0), (mode, r)
        message = r.stdout+r.stderr
        assert str(project) not in message and str(package) not in message
        if mode == "off":
            assert not message
        elif mode == "learn":
            assert not r.stderr and "additionalContext" in json.loads(r.stdout)["hookSpecificOutput"]
        else:
            assert not r.stdout and "sddflow" in r.stderr
        if mode != "off":
            assert ("Check unavailable" if defect else "Decision pending") in message, message
        print(package.parent.parent.name, defect or "pending", mode, r.returncode, round(elapsed, 3))


def inspect(package, project, env):
    assert len(list(package.glob("skills/*/SKILL.md"))) == (13 if package.parent.parent.name == "relocated" else 12)
    if package.parent.parent.name != "relocated":
        assert not (package/"skills/rules").exists()
    else:
        assert "disable-model-invocation: true" in (package/"skills/rules/SKILL.md").read_text()
    verify_kit(package/"methodologies")
    for f in (package/"methodologies").iterdir():
        f.chmod(0o600)
    script = package/"skills/spec/clarify-check.sh"
    subprocess.run(["bash", script, "--kit"], check=True, env=env, timeout=10)
    probe(package, project, env, "")
    for relative in ("methodologies/index.md", "skills/spec/clarify-check.sh"):
        file = package/relative
        original = file.read_bytes()
        if relative.endswith(".md"):
            file.write_bytes(original+b" ")
        else:
            file.unlink()
        probe(package, project, env, relative)
        file.write_bytes(original)
    probe(package, project, dict(env, PATH=str(project.parent/"tools")), "missing-python")


verify_kit(Path("docs/methodologies"))
with tempfile.TemporaryDirectory(prefix="offline kit ") as work:
    root = Path(work)
    project = root/"fictional project"
    project.mkdir()
    tools = root/"tools"
    tools.mkdir()
    for f in Path("/usr/bin").iterdir():
        if not f.name.startswith("python") and f.is_file():
            (tools/f.name).symlink_to(f)
    env = dict(PATH="/usr/bin:/bin", HOME=work, GIT_CONFIG_GLOBAL="/dev/null",
               GIT_CONFIG_NOSYSTEM="1", LC_ALL="C")
    def git(*args):
        subprocess.run(["git", *args], env=env, cwd=project, check=True, timeout=10)
    git("init", "-qb", "main")
    git("-c", "user.name=Example", "-c", "user.email=test@example.invalid",
        "commit", "--allow-empty", "-qm", "base")
    git("checkout", "-qb", "topic")
    (project/"docs/specs").mkdir(parents=True)
    (project/"docs/specs/change.md").write_text("**Status:** Draft\n## Decisions\nQ1. Which? Recommend one.\n")
    (project/"src.py").write_text("example")
    git("add", "-A")
    for package in PACKAGES:
        dest = root/"relocated"/package
        shutil.copytree(package, dest)
        inspect(dest, project, env)
    # Failure of path substitution must preserve the refusal without raw text.
    privacy = dest/"hooks/lib/privacy.sh"
    privacy.write_text("_sddflow_redact() { cat >/dev/null; return 1; }\n")
    probe(dest, project, env, "redaction")
    # A disposable previous installation includes settings and unresolved evidence.
    old = root/"installation"
    old.mkdir()
    stream = subprocess.check_output(["git", "archive", "HEAD", *map(str, PACKAGES)])
    subprocess.run(["tar", "-xf", "-", "-C", old], input=stream, check=True)
    (old/"settings").write_text("strict")
    (old/"records").write_text("Pending")
    before = inventory(old)
    saved = root/"saved"
    shutil.copytree(old, saved)
    (old/"settings").write_text("local edit")
    assert before != inventory(old)
    shutil.copy2(old/"settings", root/"preserved")
    for package in PACKAGES:
        shutil.rmtree(old/package)
        shutil.copytree(package, old/package)
        assert inventory(old/package) == inventory(package)
    (old/PACKAGES[1]/"hooks/gate.sh").unlink()
    assert inventory(old) != before
    shutil.rmtree(old)
    shutil.copytree(saved, old)
    assert inventory(old) == before and (root/"preserved").read_text() == "local edit"
    print("Restored", len(before), "previous files and preserved the edit")
