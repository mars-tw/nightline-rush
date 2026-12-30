# SPDX-License-Identifier: AGPL-3.0-only
"""Run a minimal Godot project. Do not import the full game or alter the checkout."""
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
assets = [
    "menu.gd", "kit.gd", "cup37.gd", "paddock.gd", "forks32.gd", "item_road32.gd",
    "world_locale.gd", "world_words.gd", "item32.gdshader", "data/catalog.json",
    "art/items32/night_market.png", "art/Noto.otf", "art/ui/card.gdshader",
    *("art/ui/" + key + ".png" for key in ("key", "plate", "plate_on", "bar", "bar_on", "knob", "knob_on", "flare")),
]
with tempfile.TemporaryDirectory(prefix="menu-check-") as folder:
    project = Path(folder) / "fixture"
    project.mkdir()
    for name in assets:
        (project / name).parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(root / "app" / name, project / name)
    (project / "project.godot").write_text('config_version=5\n[application]\nconfig/name="Menu Check"\n')
    for options in (["--import"], ["--script", str(root / "tests/gameplay-menu.gd")]):
        command = [sys.argv[1], "--headless", "--audio-driver", "Dummy", "--path", str(project), *options]
        proc = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90,
                              env={**os.environ, "APPDATA": folder, "XDG_DATA_HOME": folder, "XDG_CONFIG_HOME": folder, "XDG_CACHE_HOME": folder})
        log = proc.stdout.decode("utf8", "replace")
        if proc.returncode or "SCRIPT ERROR:" in log or "ERROR:" in log or ("--script" in options and "MENU_OK" not in log):
            raise SystemExit(log[-3000:])
        if "--script" in options:
            print(log.strip())
