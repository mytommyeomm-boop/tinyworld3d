#!/usr/bin/env python3
"""Cheap static checks that run without Godot: indentation, brackets, res:// references."""
import re, sys, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
errors = []

def strip(line):
    out, q, esc = [], None, False
    for ch in line:
        if q:
            if esc: esc = False
            elif ch == "\\": esc = True
            elif ch == q: q = None
            continue
        if ch in "\"'": q = ch; continue
        if ch == "#": break
        out.append(ch)
    return "".join(out)

for p in sorted(root.rglob("*.gd")):
    text = p.read_text()
    lines = text.splitlines()
    tabs = sum(1 for l in lines if l.startswith("\t"))
    spaces = sum(1 for l in lines if l.startswith(" "))
    if tabs and spaces:
        errors.append(f"{p.relative_to(root)}: mixed tab/space indentation")
    depth = {"(": 0, "[": 0, "{": 0}
    pair = {")": "(", "]": "[", "}": "{"}
    for i, l in enumerate(lines, 1):
        for ch in strip(l):
            if ch in depth: depth[ch] += 1
            elif ch in pair: depth[pair[ch]] -= 1
    if any(depth.values()):
        errors.append(f"{p.relative_to(root)}: unbalanced brackets {depth}")

for p in list(root.rglob("*.gd")) + list(root.rglob("*.tscn")) + [root / "project.godot", root / "export_presets.cfg"]:
    for ref in re.findall(r'res://[A-Za-z0-9_./-]+', p.read_text()):
        if ref.endswith("/") or "*" in ref or "QA/results" in ref: continue
        if not (root / ref[6:]).exists():
            errors.append(f"{p.relative_to(root)}: missing {ref}")

if errors:
    print("\n".join(errors)); sys.exit(1)
print("static lint OK")
