"""Render MiraiIcon offscreen with the installed fonts and measure visible bounds."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

source = Path("quickshell")
keys = re.findall(r"(\w+): \{ material:", (source / "theme/Icons.qml").read_text())
qml = shutil.which("qml6") or "/usr/lib/qt6/bin/qml"


def singleton(folder, name, body):
    (folder / (name + ".qml")).write_text("pragma Singleton\nimport QtQuick\nQtObject { " + body + " }\n")
    with (folder / "qmldir").open("a") as module:
        module.write(f"singleton {name} 1.0 {name}.qml\n")


def prepare(work):
    for folder in ("components", "theme", "services"):
        (work / folder).mkdir()
    for path in ("components/MiraiIcon.qml", "theme/Icons.qml"):
        shutil.copyfile(source / path, work / path)
    (work / "theme/qmldir").write_text("singleton Icons 1.0 Icons.qml\n")
    singleton(work / "theme", "Fonts", "function scale(n) {return n}\n" +
              "\n".join("property int size" + k + ": 16" for k in "Xs Small Large Title Display Hero Giant".split()))
    singleton(work / "services", "ThemeService", 'property color fg: "white"')
    singleton(work / "services", "ConfigService", 'property var appearance: ({iconPack: "material"})')
    data = os.getenv("XDG_DATA_HOME") or str(Path.home() / ".local/share")
    singleton(work / "services", "MiraiPaths", "property string data: " + json.dumps(data))
    shutil.copyfile("tests/icons.qml", work / "main.qml")


def measure(path, size, pack):
    raw = subprocess.check_output(["magick", path, "-depth", "8", "gray:-"])
    cell = int(len(raw) ** 0.5) // 12
    assert len(raw) == (12 * cell) ** 2
    scale = cell / 48
    for i, key in enumerate(keys + ["unknown"]):
        x, y = i % 12 * cell, i // 12 * cell
        points = [(a, b) for b in range(cell) for a in range(cell)
                  if raw[(y + b) * 12 * cell + x + a] > 80]
        assert points, (key, pack, size, "blank")
        for values in zip(*points):
            error = abs(min(values) + max(values) + 1 - cell) / (2 * scale)
            assert error <= 2, (key, pack, size, "offset", error)
            assert min(values) > 0 and max(values) < cell - 1, (key, pack, size, "overflow")
    return raw


with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    prepare(work)
    for scale in ("1", "1.25", "2"):
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   XDG_RUNTIME_DIR=tmp, QT_SCALE_FACTOR=scale)
        subprocess.run([qml, "main.qml"], cwd=work, env=env, check=True, timeout=12)
        for size in (15, 16, 19, 22, 28):
            for pack in ("material", "nerd"):
                image = work / f"{pack}-{size}.png"
                assert image.exists(), image
                pixels = measure(image, size, pack)
                if pack == "material":
                    material = pixels
                else:
                    assert pixels != material, "Icon pack did not switch"
                image.unlink()
        print(f"Icon alignment passed at {scale}x for {len(keys)} keys in both packs")
