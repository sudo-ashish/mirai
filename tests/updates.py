"""Exercise the real update CLI against disposable local repositories."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

cli = Path("bin/mirai").resolve()
with tempfile.TemporaryDirectory() as folder:
    home = Path(folder)
    state = home / "state/mirai"
    current = home / "data/mirai/current"
    local = home / "checkout"
    origin = home / "remote"
    for path in (origin, current, state):
        path.mkdir(parents=True)
    (state / "repo-path").write_text(str(local))
    (home / "pgrep").write_text("#!/bin/sh\nexit 1\n")
    (home / "pgrep").chmod(0o755)
    env = dict(HOME=folder, XDG_RUNTIME_DIR=folder, XDG_STATE_HOME=str(state.parent),
               XDG_DATA_HOME=str(current.parent.parent), PATH=folder + ":" + os.environ["PATH"])

    def git(*args, cwd=origin):
        return subprocess.check_output(["git", "-c", "user.name=Test", "-c", "user.email=test@example.org",
                                        *args], cwd=cwd, env=env, text=True).strip()

    def update(*args, fail=False):
        p = subprocess.run([cli, "updates", *args], env=env, capture_output=True, text=True, timeout=20)
        assert p.returncode == int(fail), (p.stdout, p.stderr)
        return json.loads(p.stdout)

    git("init", "-q", "-b", "main")
    (origin / "lib").mkdir()
    (origin / "lib/deploy.py").write_text("""
import os, subprocess, pathlib, sys
version = pathlib.Path(os.environ['XDG_DATA_HOME']) / 'mirai/current/version'
if sys.argv[1] == 'rollback':
    version.write_text(version.with_suffix('.old').read_text())
else:
    version.with_suffix('.old').write_text(version.read_text())
    version.write_text(subprocess.check_output(['git','rev-parse','--short','HEAD'],text=True))
""")
    git("add", ".")
    git("commit", "-qm", "Initial")
    git("clone", "-q", str(origin), str(local))
    first = git("rev-parse", "--short", "HEAD")
    (current / "version").write_text(first)
    assert update("check")["message"].endswith("up to date.")
    git("commit", "--allow-empty", "-qm", "New release")
    available = update("check")
    assert available["available"] and available["changes"] == "New release"
    assert git("rev-parse", "--short", "HEAD", cwd=local) == first
    update("install", "bad-revision", fail=True)
    assert update("check")["available"]
    script = local / "lib/deploy.py"
    script.write_text(script.read_text() + "# edit")
    assert "stash" in update("check", fail=True)["message"]
    git("restore", "lib/deploy.py", cwd=local)
    version = update("check")["latest"]
    (home / "hyprctl").write_text("#!/bin/sh\nexit 1\n")
    (home / "hyprctl").chmod(0o755)
    env["HYPRLAND_INSTANCE_SIGNATURE"] = "test"
    update("install", version, fail=True)
    assert (current / "version").read_text() == first
    del env["HYPRLAND_INSTANCE_SIGNATURE"]
    assert update("check")["available"]
    assert update("install", version)["message"].startswith("Update installed")
    assert version.startswith(update("status")["installed"])
    git("commit", "--allow-empty", "-qm", "Local", cwd=local)
    assert "Local commits" in update("check", fail=True)["message"]
    origin.rename(home / "offline")
    assert "connectivity" in update("check", fail=True)["message"]
    print("Update checks, guarded installs and recovery passed")
