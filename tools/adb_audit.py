"""Small ADB UI audit helper. Targets the separate pharmacy audit installation."""
from __future__ import annotations

import argparse
import csv
import io
import json
import os
import re
import shlex
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path

SERIAL = os.environ.get("ADB_SERIAL", "ad4055920506")
PACKAGE = "com.pharmabilling.pharmabilling_mobile.audit"
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / ".adb-audit"


def adb(*args: str, binary: bool = False):
    result = subprocess.run(
        ["adb", "-s", SERIAL, *map(str, args)], capture_output=True, timeout=60
    )
    if result.returncode:
        raise RuntimeError(result.stderr.decode("utf-8", "replace"))
    return result.stdout if binary else result.stdout.decode("utf-8", "replace")


def dump(name: str = "screen"):
    OUT.mkdir(exist_ok=True)
    for attempt in range(3):
        status = adb("shell", "uiautomator", "dump", "/sdcard/pharma_audit_ui.xml")
        if "dumped to" in status:
            break
        time.sleep(1)
    else:
        raise RuntimeError(f"Could not capture Android UI: {status}")
    raw = adb("shell", "cat", "/sdcard/pharma_audit_ui.xml")
    (OUT / f"{name}.xml").write_text(raw, encoding="utf-8")
    tree = ET.fromstring(raw)
    nodes = []
    for element in tree.iter("node"):
        data = element.attrib
        if data.get("text") or data.get("content-desc") or data.get("clickable") == "true":
            nodes.append({key: data.get(key, "") for key in (
                "text", "content-desc", "class", "resource-id", "bounds",
                "clickable", "enabled", "focused", "checked", "scrollable",
            )})
    if name != "before_action":
        (OUT / f"{name}.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))
    return nodes


def select(nodes, label: str, index: int = 0):
    if label.startswith("field:"):
        fields = [n for n in nodes if n["class"] == "android.widget.EditText"]
        label_index = int(label.split(":", 1)[1])
        chosen = fields[label_index]
        nodes, label = [chosen], chosen["text"] or chosen["content-desc"]
    exact = [n for n in nodes if label in (n["text"], n["content-desc"])]
    matches = exact or [n for n in nodes if label.lower() in (n["text"] + " " + n["content-desc"]).lower()]
    if len(matches) <= index:
        raise LookupError(f"Cannot find visible UI node {label!r}; matches={len(matches)}")
    node = matches[index]
    bounds = list(map(int, re.findall(r"\d+", node["bounds"])))
    if len(bounds) != 4:
        raise ValueError(f"Invalid node bounds: {node}")
    return node, ((bounds[0] + bounds[2]) // 2, (bounds[1] + bounds[3]) // 2)


def tap(label: str, index: int = 0):
    node, point = select(dump("before_action"), label, index)
    adb("shell", "input", "tap", *point)
    record("tap", [label, index, point])
    return node


def fill(label: str, value: str, index: int = 0):
    node = tap(label, index)
    length = len(node["text"]) + 1
    adb("shell", "input", "keyevent", "KEYCODE_MOVE_END")
    adb("shell", "input", "keyevent", *(["KEYCODE_DEL"] * length))
    adb("shell", "input", "keyevent", *(["KEYCODE_FORWARD_DEL"] * length))
    if value:
        if not value.isascii() or any(c in value for c in "'\";&|<>`$\\"):
            raise ValueError("This helper accepts shell-safe ASCII test values only.")
        adb("shell", "input", "text", value.replace(" ", "%s"))
    record("fill", [label, value, index])


def record(action: str, values):
    OUT.mkdir(exist_ok=True)
    with (OUT / "actions.jsonl").open("a", encoding="utf-8") as log:
        log.write(json.dumps({"time": time.time(), "action": action, "values": values}) + "\n")


def read_sql(sql: str):
    if not sql.lstrip().upper().startswith(("SELECT ", "PRAGMA ")):
        raise ValueError("Only read-only audit database probes are allowed.")
    raw = adb("shell", "run-as", PACKAGE, "sqlite3", "-header", "-csv",
        "databases/pharmacy.db", shlex.quote(sql))
    rows = list(csv.DictReader(io.StringIO(raw)))
    for row in rows:
        for key, value in row.items():
            if value is not None and re.fullmatch(r"-?\d+", value):
                row[key] = int(value)
            elif value is not None and re.fullmatch(r"-?\d+\.\d+", value):
                row[key] = float(value)
    return rows


def result(name: str, passed: bool, details: str = ""):
    OUT.mkdir(exist_ok=True)
    with (OUT / "results.jsonl").open("a", encoding="utf-8") as log:
        log.write(json.dumps({"name": name, "passed": passed, "details": details, "time": time.time()}) + "\n")
    print(json.dumps({"name": name, "passed": passed, "details": details}, ensure_ascii=True))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["dump", "tap", "fill", "tapxy", "swipe", "key", "launch"])
    parser.add_argument("values", nargs="*")
    parser.add_argument("--name", default="screen")
    parser.add_argument("--index", type=int, default=0)
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True)
    if args.action == "tap":
        tap(args.values[0], args.index)
    elif args.action == "fill":
        fill(args.values[0], args.values[1], args.index)
    elif args.action in ("tapxy", "swipe", "key"):
        commands = {"tapxy": "tap", "swipe": "swipe", "key": "keyevent"}
        adb("shell", "input", commands[args.action], *args.values)
    elif args.action == "launch":
        adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/com.pharmabilling.pharmabilling_mobile.MainActivity")
    time.sleep(0.4)
    nodes = dump(args.name)
    print(json.dumps(nodes, ensure_ascii=True, indent=2))
    with (OUT / "actions.jsonl").open("a", encoding="utf-8") as log:
        log.write(json.dumps({"time": time.time(), "action": args.action, "values": args.values, "snapshot": args.name}) + "\n")


if __name__ == "__main__":
    main()
