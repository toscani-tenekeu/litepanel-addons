#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
python3 - "$STORE/$u" "$u" "$(running "$u" && echo 1 || echo 0)" <<'PY'
import glob, json, os, sys, time
d, u, busy = sys.argv[1:4]
rows = []
if busy == "1":
    rows.append({"id": "_running", "date": "Now", "parts": "", "size": "", "status": "Running"})
for f in sorted(glob.glob(os.path.join(d, f"{u}-*.tar.gz")), reverse=True):
    try:
        m = json.load(open(f + ".json"))
    except Exception:
        m = {}
    st = os.stat(f)
    parts = ", ".join(m.get("parts", [])) or ("files, databases" if not m else "account only")
    size = st.st_size
    h = f"{size / 1073741824:.1f} GB" if size >= 1073741824 else f"{size // 1048576} MB" if size >= 1048576 else f"{(size + 1023) // 1024} KB"
    rows.append({"id": os.path.basename(f), "date": time.strftime("%Y-%m-%d %H:%M", time.localtime(m.get("created", st.st_mtime))), "parts": parts, "size": h, "status": "Ready"})
print(json.dumps(rows))
PY
