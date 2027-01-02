"""Stage managed files and switch releases under a per-user deployment lock."""
import argparse
import fcntl
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import uuid

repo = Path(__file__).resolve().parents[1]
home = Path.home()
data = Path(os.getenv("MIRAI_DEPLOY_DIR") or Path(os.getenv("XDG_DATA_HOME") or home / ".local/share") / "mirai").absolute()
bindir = Path(os.getenv("XDG_BIN_HOME") or home / ".local/bin").absolute()
state = Path(os.getenv("XDG_STATE_HOME") or home / ".local/state") / "mirai"
current = data / "current"
previous = data / "previous"
releases = data / "releases"
native = ("mirai-lockstate-monitor", "mirai-bluetooth-agent")
scripts = ("default-browser", "mirai", "mirai-theme-apply", "mirai-bluetooth",
           "mirai-clipboard-monitor", "mirai-pkg", "mirai-dns", "mirai-display", "mirai-screenshot",
           "mirai-wallpaper", "mirai-network-qr", "tui-launch", "webapp-create")


def link(path, target):
    tmp = path.with_name(".mirai-" + uuid.uuid4().hex)
    tmp.symlink_to(os.path.relpath(target, path.parent))
    os.replace(tmp, path)


def stage(group):
    releases.mkdir(exist_ok=True)
    dest = Path(tempfile.mkdtemp(prefix="release-", dir=releases))
    try:
        if group != "all" and current.is_dir():
            shutil.copytree(current, dest, dirs_exist_ok=True)
        (dest / "bin").mkdir(exist_ok=True)
        for name, owner in (("quickshell", "shell"), ("hypr", "dotfiles"), ("zsh", "dotfiles")):
            if group in ("all", owner):
                if (dest / name).exists():
                    shutil.rmtree(dest / name)
                shutil.copytree(repo / name, dest / name)
        if group in ("all", "shell"):
            with tempfile.TemporaryDirectory() as build:
                subprocess.run(["make", "-C", repo, "all", "BUILD_DIR=" + build], check=True)
                for name in native:
                    shutil.copy2(Path(build) / name, dest / "bin" / name)
        if group in ("all", "scripts"):
            for name in scripts:
                src = repo / "bin" / name
                if src.read_bytes().startswith(b"#!/usr/bin/env python"):
                    compile(src.read_bytes(), str(src), "exec")
                else:
                    subprocess.run(["bash", "-n", src], check=True)
                shutil.copy2(src, dest / "bin" / name)
            if (dest / "lib").exists():
                shutil.rmtree(dest / "lib")
            shutil.copytree(repo / "lib", dest / "lib", ignore=shutil.ignore_patterns("__pycache__"))
            for name in ("runtime.sh", "terminal.sh", "ipc.sh", "update.sh", "deploy.py", "update_status.py"):
                if not (dest / "lib" / name).is_file():
                    raise ValueError("Missing CLI module " + name)
            for script in (dest / "lib").glob("*.py"):
                compile(script.read_bytes(), str(script), "exec")
            for script in (dest / "lib").glob("*.sh"):
                subprocess.run(["bash", "-n", script], check=True)
        for name in ("quickshell/shell.qml", "hypr/hyprland.lua"):
            if (dest / name.split("/")[0]).exists() and not (dest / name).stat().st_size:
                raise ValueError("Empty entry point " + name)
        if group in ("all", "shell"):
            compiler = shutil.which("qmlcachegen") or "/usr/lib/qt6/qmlcachegen"
            if Path(compiler).is_file():
                with tempfile.TemporaryDirectory() as cache:
                    for source in (dest / "quickshell").rglob("*"):
                        if source.suffix in (".qml", ".js"):
                            output = Path(cache) / (source.name + "c")
                            subprocess.run([compiler, "-o", output, source], check=True)
            else:
                print("Warning: qmlcachegen unavailable, skipping QML compilation")
        for path in (dest / "bin").iterdir():
            if not os.access(path, os.X_OK):
                raise ValueError(f"{path} is not executable")
        rev = subprocess.run(["git", "-C", repo, "rev-parse", "--short", "HEAD"],
                             capture_output=True, text=True).stdout.strip()
        (dest / "version").write_text((rev or "local") + "\n")
        return dest
    except BaseException:
        shutil.rmtree(dest)
        raise


def activate(dest):
    # Existing real files are retained on the same filesystem for migration.
    entries = [(data / name, current / name) for name in ("quickshell", "hypr", "zsh")
               if (dest / name).exists()]
    entries += [(bindir / p.name, current / "bin" / p.name) for p in (dest / "bin").iterdir()]
    bindir.mkdir(parents=True, exist_ok=True)
    old = current.resolve() if current.is_dir() else None
    changed = []
    try:
        for path, target in entries:
            if path.is_symlink() and path.readlink() == Path(os.path.relpath(target, path.parent)):
                continue
            backup = None
            if path.exists() or path.is_symlink():
                backup = path.with_name("." + path.name + ".before-" + dest.name)
                if backup.exists() or backup.is_symlink():
                    raise FileExistsError(backup)
                path.rename(backup)
                print("Preserved", backup)
            changed.append((path, backup))
            link(path, target)
        if old:
            link(previous, old)
        link(current, dest)
    except BaseException:
        for path, backup in reversed(changed):
            path.unlink(missing_ok=True)
            if backup:
                backup.rename(path)
        raise
    print("Active release", dest.name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("group", choices=["all", "scripts", "shell", "dotfiles", "rollback", "check"])
    args = parser.parse_args()
    data.mkdir(parents=True, exist_ok=True)
    with (data / ".deploy.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        for pointer in (current, previous):
            if pointer.exists() or pointer.is_symlink():
                if not pointer.is_symlink() or pointer.resolve().parent != releases.resolve():
                    raise ValueError(f"Unmanaged release path: {pointer}")
        if args.group == "rollback":
            dest = previous.resolve(strict=True)
            required = ("bin/mirai", "quickshell/shell.qml", "hypr/hyprland.lua", "zsh/.zshrc",
                        "lib/runtime.sh", *("bin/" + name for name in native))
            if dest.parent != releases.resolve() or not all((dest / file).is_file() for file in required):
                raise SystemExit("No complete previous release")
        else:
            dest = stage("all" if args.group == "check" else args.group)
            if args.group == "check":
                shutil.rmtree(dest)
                return
            state.mkdir(parents=True, exist_ok=True)
            (state / "repo-path").write_text(str(repo) + "\n")
        activate(dest)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Deployment failed: {error}")
