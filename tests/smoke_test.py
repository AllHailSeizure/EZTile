"""Start Pixelorama with the built extension and verify tool registration."""

import json
import os
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

PLUGIN = "EZTile"
TOOL = "TileSelect"
MARKER = "SMOKE TEST PASSED: " + PLUGIN

PROBE_SCRIPT = """
extends Node

func _ready() -> void:
    for frame in 120:
        await get_tree().process_frame
        var api = get_node_or_null("/root/ExtensionsApi")
        var tools = get_node_or_null("/root/Tools")
        if api != null and tools != null:
            if not api.get_main_nodes("EZTile").is_empty() and tools.tools.has("TileSelect"):
                print("SMOKE TEST PASSED: EZTile")
                get_tree().quit(0)
                return
    push_error("Smoke test did not find the extension and its registered tool")
    get_tree().quit(1)
"""

PROBE_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://src/Extensions/CISmokeTest/Main.gd" id="1"]

[node name="Main" type="Node"]
script = ExtResource("1")
"""

def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python smoke_test.py /path/to/Pixelorama")
    executable = Path(sys.argv[1]).resolve()
    package = Path("dist") / (PLUGIN + ".zip")
    if not package.is_file():
        raise SystemExit(f"Missing extension package: {package}")

    with tempfile.TemporaryDirectory(prefix="pixelorama-smoke-") as temporary:
        profile = Path(temporary)
        data = profile / "data"
        extensions = data / "pixelorama" / "extensions"
        extensions.mkdir(parents=True)
        (data / "pixelorama" / "config.ini").write_text(
            f"[extensions]\\n{PLUGIN}=true\\nCISmokeTest=true\\n", encoding="utf-8"
        )
        (extensions / package.name).write_bytes(package.read_bytes())
        manifest = {
            "name": "CISmokeTest",
            "display_name": "CI Smoke Test",
            "description": "Checks extension startup.",
            "author": "CI",
            "version": "0.1",
            "supported_api_versions": [10],
            "license": "MIT",
            "nodes": ["Main.tscn"],
        }
        with zipfile.ZipFile(extensions / "CISmokeTest.zip", "w") as archive:
            prefix = "src/Extensions/CISmokeTest/"
            archive.writestr(prefix + "extension.json", json.dumps(manifest))
            archive.writestr(prefix + "Main.tscn", PROBE_SCENE)
            archive.writestr(prefix + "Main.gd", PROBE_SCRIPT)

        env = os.environ.copy()
        env["HOME"] = str(profile)
        env["XDG_DATA_HOME"] = str(data)
        env["XDG_CONFIG_HOME"] = str(profile / "config")
        env["XDG_CACHE_HOME"] = str(profile / "cache")
        result = subprocess.run(
            [str(executable), "--headless", "--fixed-fps", "60", "--quit-after", "1200"],
            env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
        )
        print(result.stdout)
        errors = [
            line for line in result.stdout.splitlines()
            if ("SCRIPT ERROR:" in line or "ERROR:" in line or "Incompatible API" in line)
            and '!actions.custom_samplers.has(function->arguments[j].tex_builtin)' not in line
        ]
        if result.returncode or MARKER not in result.stdout or errors:
            raise SystemExit("Pixelorama extension smoke test failed")
        print(f"{PLUGIN} loaded and registered {TOOL} in Pixelorama.")

if __name__ == "__main__":
    main()
