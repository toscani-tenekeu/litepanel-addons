#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
python3 - "$STORE" <<'PY'
import glob, json, os, subprocess, sys, time
store = sys.argv[1]
def busy(n):
    return any(subprocess.run(["systemctl", "is-active", "--quiet", f"lp-{k}-{n}"]).returncode == 0 for k in ("backup", "restore"))
rows = []
for n in ("panel",):
    if busy(n): rows.append({"id": "_running_panel", "account": "Whole panel", "date": "Now", "parts": "", "size": "", "status": "Running"})
for f in glob.glob(os.path.join(store, "*", "*.tar.gz")):
    folder = os.path.basename(os.path.dirname(f))
    if folder.startswith("."):
        continue
    try:
        m = json.load(open(f + ".json"))
    except Exception:
        m = {}
    st = os.stat(f)
    size = st.st_size
    h = f"{size / 1073741824:.1f} GB" if size >= 1073741824 else f"{size // 1048576} MB" if size >= 1048576 else f"{(size + 1023) // 1024} KB"
    kind = m.get("kind", "user")
    who = "Whole panel" if kind == "panel" else (m.get("name") or folder) + (" (reseller and its accounts)" if kind == "reseller" else "")
    rows.append({"id": f"{folder}/{os.path.basename(f)}", "account": who, "date": time.strftime("%Y-%m-%d %H:%M", time.localtime(m.get("created", st.st_mtime))),
                 "parts": ", ".join(m.get("parts", [])), "size": h, "status": "Ready", "_t": m.get("created", st.st_mtime)})
rows.sort(key=lambda r: -r.get("_t", 9e12))
for r in rows: r.pop("_t", None)
print(json.dumps(rows))
PY
