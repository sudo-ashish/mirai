"""Machine-readable update checks and restart-independent Settings jobs."""
import fcntl
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time

root = Path(__file__).resolve().parents[1]
home = Path.home()
state = Path(os.getenv("XDG_STATE_HOME") or home / ".local/state") / "mirai"
data = Path(os.getenv("XDG_DATA_HOME") or home / ".local/share") / "mirai"
cache = state / "updates.json"
os.environ.update(GIT_TERMINAL_PROMPT="0", GIT_SSH_COMMAND="ssh -o BatchMode=yes", GIT_ASKPASS="/bin/false")


def read(path, default=""):
    return path.read_text().strip() if path.is_file() else default


def save(info):
    temp = cache.with_suffix(".tmp")
    temp.write_text(json.dumps(info))
    temp.replace(cache)


def status():
    try:
        info = json.loads(read(cache, "{}"))
    except ValueError:
        info = {}
    installed = read(data / "current/version", "local")
    if installed != info.get("installed"):
        info = {"installed": installed, "message": "Check for a new build."}
    return info


def check(info, repo):
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=repo, stderr=subprocess.DEVNULL,
                                       timeout=35, text=True, errors="replace").strip()

    if not (repo / ".git").exists():
        raise ValueError("Mirai checkout missing. Verify the installation path.")
    if git("branch", "--show-current") != "main":
        raise ValueError("Switch the checkout to main to update from Settings.")
    try:
        if git("rev-parse", "--abbrev-ref", "@{u}") != "origin/main":
            raise ValueError("Settings requires main tracking origin/main.")
    except subprocess.CalledProcessError:
        raise ValueError("No upstream configured for main.") from None
    if git("status", "--porcelain", "--untracked-files=no"):
        raise ValueError("Commit or stash local changes before updating.")
    try:
        git("fetch", "--no-tags", "origin", "refs/heads/main:refs/remotes/origin/main")
    except subprocess.CalledProcessError:
        raise ValueError("Cannot reach origin/main. Check connectivity and Git access.") from None
    latest = git("rev-parse", "origin/main")
    if git("merge-base", "HEAD", latest) != git("rev-parse", "HEAD"):
        raise ValueError("Local commits differ from origin/main. Review the checkout manually.")
    installed = info["installed"]
    info.update(latest=latest, checked=int(time.time()))
    if installed and latest.startswith(installed) and git("rev-parse", "HEAD") == latest:
        info.update(message="Mirai is up to date.")
        return
    base = git("rev-parse", "HEAD")
    if installed != "local" and installed.isalnum():
        try:
            base = git("rev-parse", "--verify", installed + "^{commit}")
        except subprocess.CalledProcessError:
            pass
    changes = git("log", "-8", "--format=%s", base + ".." + latest)
    info.update(available=True, message="Update available", changes=changes[:1200])


def install(info, target):
    if not info.get("available") or target != info.get("latest"):
        raise ValueError("The selected update changed. Check again.")
    info.update(busy=True, message="Verifying the selected build…")
    save(info)
    stages = {"Building release": "Building and validating…", "Reloading session": "Restarting Mirai…",
              "Session reload failed. Restoring previous release.": "Restoring the previous release…"}
    with subprocess.Popen([root / "bin/mirai", "update", "--reviewed", target], stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, errors="replace") as job:
        for line in job.stdout:
            if line.strip() in stages:
                info.update(message=stages[line.strip()])
                save(info)
    if job.returncode:
        raise ValueError("Update failed. Check the update log and retry.")
    info.update(installed=read(data / "current/version"), available=False, busy=False,
                changes="", message="Update installed successfully.")


def system_info():
    def version(*cmd):
        try:
            output = subprocess.check_output(cmd, stderr=subprocess.STDOUT, timeout=3, text=True).strip()
            return output.splitlines()[0] if output else "Unknown"
        except (OSError, subprocess.SubprocessError):
            return "Unknown"
    cpu = next((line.split(":", 1)[1].strip() for line in read(Path("/proc/cpuinfo")).splitlines()
                if line.startswith("model name")), platform.machine())
    return {"Operating system": platform.freedesktop_os_release()["PRETTY_NAME"], "Kernel": platform.release(),
            "Hyprland": version("Hyprland", "--version"), "Quickshell": version("qs", "--version"),
            "Qt": version("/usr/lib/qt6/bin/qtpaths6", "--qt-version"), "Processor": cpu,
            "Memory": "%.1f GiB" % (os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE") / 2**30)}


def main(action, *args):
    if action == "info":
        return system_info()
    state.mkdir(parents=True, exist_ok=True)
    with (state / "updates-job.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return dict(status(), busy=True)
        info = status()
        if info.get("busy"):
            info.update(busy=False, error=True, message="Update interrupted. Check again.")
            save(info)
        if action == "status":
            return info
        try:
            if action == "check":
                info = dict(installed=info["installed"], attempted=int(time.time()), busy=True, message="Checking origin/main…")
                save(info)
                check(info, Path(read(state / "repo-path", str(root))))
            elif action == "install" and len(args) == 1:
                install(info, args[0])
            else:
                raise ValueError("Use status, check, install BUILD or info.")
        except (ValueError, OSError, subprocess.SubprocessError) as error:
            info = dict(installed=read(data / "current/version", "local"), error=True, attempted=int(time.time()),
                        message=str(error) if isinstance(error, ValueError) else "Update unavailable. Check Git and retry.")
        info.update(busy=False)
        save(info)
        return info


if __name__ == "__main__":
    result = main(*sys.argv[1:])
    print(json.dumps(result))
    sys.exit(int(result.get("error", False)))
