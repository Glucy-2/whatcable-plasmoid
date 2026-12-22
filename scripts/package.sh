#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_FILE="${1:-${ROOT_DIR}/whatcable-plasmoid.plasmoid}"

python3 - "$ROOT_DIR" "$OUT_FILE" <<'PY'
import os
import sys
import zipfile

root_dir, out_file = sys.argv[1], sys.argv[2]
include_paths = ["metadata.json", "LICENSE", "contents"]

with zipfile.ZipFile(out_file, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for rel in include_paths:
        full = os.path.join(root_dir, rel)
        if os.path.isfile(full):
            zf.write(full, rel)
        elif os.path.isdir(full):
            for dirpath, dirnames, filenames in os.walk(full):
                dirnames[:] = sorted(d for d in dirnames if d != "__pycache__" and not d.startswith("."))
                filenames.sort()
                for fn in filenames:
                    if fn.startswith(".") or fn.endswith((".pyc", ".pyo")):
                        continue
                    fp = os.path.join(dirpath, fn)
                    arcname = os.path.relpath(fp, root_dir)
                    zf.write(fp, arcname)

print(f"Packaged: {out_file}")
PY
