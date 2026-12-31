#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Mirko Leesch. This license applies to this file only,
# not to the rest of this repository.
"""ollama_orphans.py - lists orphaned Ollama blobs. Deletes NOTHING (read-only).

Usage:  python3 ollama_orphans.py [~/.ollama/models]
"""
import json
import os
import sys

root = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/.ollama/models")
manifests = os.path.join(root, "manifests")
blobs = os.path.join(root, "blobs")

referenced = set()
models = []
for dirpath, _, files in os.walk(manifests):
    for name in files:
        path = os.path.join(dirpath, name)
        try:
            with open(path) as f:
                m = json.load(f)
        except Exception:
            continue
        rel = os.path.relpath(path, manifests).split(os.sep)
        models.append(rel[-2] + ":" + rel[-1])
        referenced.add(m["config"]["digest"].replace(":", "-"))
        for layer in m.get("layers", []):
            referenced.add(layer["digest"].replace(":", "-"))

total = orphan = partial = 0
n = n_orphan = n_partial = 0
for b in os.listdir(blobs):
    size = os.path.getsize(os.path.join(blobs, b))
    total += size
    n += 1
    if b.endswith("-partial") or "-partial" in b:
        partial += size
        n_partial += 1
    elif b not in referenced:
        orphan += size
        n_orphan += 1

gb = lambda x: "%.2f GB" % (x / 1e9)
print("Models (%d): %s" % (len(models), ", ".join(models) or "-"))
print("Blobs total:     %s in %d files" % (gb(total), n))
print("Orphaned:        %s in %d files" % (gb(orphan), n_orphan))
print("Leftover partial: %s in %d files" % (gb(partial), n_partial))
print("(Nothing was changed.)")
