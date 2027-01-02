"""Exercise display transactions without a running compositor."""
from pathlib import Path
import json
import re
import runpy
import tempfile
import unittest

class Displays(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.state = Path(tmp.name) / "displays.json"
        self.execute = runpy.run_path("bin/mirai-display")["execute"]
        self.execute.__globals__.update(STATE=self.state, hypr=self.hypr)
        self.panel = dict(name="DP-1", make="Example", model="A", serial="1",
                          width=1920, height=1080, x=-1920, y=0, transform=2,
                          refreshRate=59.94, scale=1,
                          availableModes=["1920x1080@59.94Hz", "1920x1080@143.98Hz", "1280x720@240Hz"])
        self.outputs = [self.panel]
        self.applied = []
        self.reject = False

    def hypr(self, command, arg):
        if command == "monitors":
            return json.dumps(self.outputs)
        self.assertEqual(command, "eval")
        self.assertIn("position = '-1920x0'", arg)
        self.assertIn("transform = 2", arg)
        self.applied.append(arg)
        if not self.reject:
            self.panel.update(refreshRate=float(re.search(r"@([\d.]+)", arg)[1]),
                              scale=float(re.search(r"scale = ([\d.]+)", arg)[1]))
        return "ok"

    def test_restart(self):
        self.execute(["rate", "DP-1", "144"])
        self.execute(["scale", "DP-1", "1.25"])
        self.panel.update(refreshRate=59.94, scale=1)
        self.execute(["restore"])
        self.assertEqual((self.panel["refreshRate"], self.panel["scale"]), (143.98, 1.25))
        self.execute(["restore"])
        self.assertEqual(len(self.applied), 3)

    def test_different_display_or_mode(self):
        self.execute(["scale", "DP-1", "1.5"])
        self.panel.update(scale=1, serial="2")
        self.execute(["restore"])
        self.panel.update(serial="1", width=1280)
        self.execute(["restore"])
        self.outputs.clear()
        self.execute(["restore"])
        self.assertEqual(len(self.applied), 1)

    def test_failed_change(self):
        self.execute(["scale", "DP-1", "1.25"])
        original = self.state.read_bytes()
        self.reject = True
        for key, value in [("rate", "240"), ("scale", "nan"), ("scale", "1.75")]:
            with self.assertRaises(ValueError):
                self.execute([key, "DP-1", value])
        self.assertEqual(original, self.state.read_bytes())

if __name__ == "__main__":
    unittest.main()
