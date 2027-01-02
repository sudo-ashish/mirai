"""Run deployment checks with isolated XDG roots and no desktop session."""
import fcntl
import os
from pathlib import Path
import subprocess
import tempfile

with tempfile.TemporaryDirectory(prefix="mirai test ") as folder:
    home = Path(folder)
    data = home / "data/mirai"
    cli = home / "commands/mirai"
    mock = home / "mock"
    mock.mkdir()
    for command in ("pgrep", "hyprctl"):
        path = mock / command
        path.write_text("#!/bin/sh\nexit 1\n")
        path.chmod(0o755)
    env = dict(HOME=folder, PATH=f"{mock}:{os.environ['PATH']}", XDG_CONFIG_HOME=str(home / "config"),
               XDG_BIN_HOME=str(cli.parent), XDG_DATA_HOME=str(data.parent),
               XDG_RUNTIME_DIR=folder, XDG_STATE_HOME=str(home / "state"))

    def run(*args, success=True, **changes):
        result = subprocess.run(args, env=env | changes, text=True, capture_output=True, timeout=45)
        assert (result.returncode == 0) == success, (args, result.stdout, result.stderr)
        return result.stdout

    before = set(home.rglob("*"))
    run("./install.sh", "--dry-run")
    assert set(home.rglob("*")) == before
    legacy = data / "quickshell"
    legacy.mkdir(parents=True)
    (legacy / "local").write_text("keep")
    override = home / "config/hypr/hyprland.lua"
    override.parent.mkdir(parents=True)
    override.write_text("personal")
    run("make", "deploy")
    first = (data / "current").resolve()
    assert (legacy / "shell.qml").is_file()
    assert next(data.glob(".quickshell.before-*/local")).read_text() == "keep"
    assert str(data) in run(cli, "paths")
    assert run(cli, "version").strip()
    assert not (home / "config/themes").exists()
    run(cli, "update", "--check")
    assert (data / "current").resolve() == first
    with (home / "state/mirai/update.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        run(cli, "rollback", success=False)
    run("make", "deploy", CC="false", success=False)
    assert (data / "current").resolve() == first
    with (data / ".deploy.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        run("python3", "lib/deploy.py", "all", success=False)
    run("make", "deploy")
    second = (data / "current").resolve()
    assert first != second
    run(cli, "rollback", HYPRLAND_INSTANCE_SIGNATURE="mock", success=False)
    assert (data / "current").resolve() == second
    run(cli, "rollback")
    assert (data / "current").resolve() == first
    assert override.read_text() == "personal"
    assert "Active release" in run(cli, "logs")
    # Exercise the asset stage with synthetic files. Stub out desktop integration.
    theme = home / "config/themes/personal/colors.toml"
    theme.parent.mkdir(parents=True)
    theme.write_text("personal")
    run("bash", "-ec", """
        source installer/stages/06-assets.sh
        configure_nautilus_bookmarks() { :; }
        configure_default_mimeapps() { :; }
        xdg-user-dirs-update() { :; }
        DRY_RUN=0 CONFIG_HOME=$XDG_CONFIG_HOME DATA_HOME=$XDG_DATA_HOME
        BIN_DIR=$XDG_BIN_HOME MIRAI_DATA_DIR=$DATA_HOME/mirai REPO_ROOT=$PWD
        step_assets
    """)
    assert theme.read_text() == "personal"
    assert list(theme.parent.parent.iterdir()) == [theme.parent]
    assert not (home / "Pictures/Background").exists()
    print("Deployment checks passed")
