#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in "$STACKS"/*/; do
  [ -f "$d/compose.yaml" ] || continue
  dc "$(basename "$d")" down >/dev/null 2>&1 || true
done
systemctl disable --now docker docker.socket 2>/dev/null || true
echo "Docker stopped. Stacks, images and volumes were kept; remove the docker-ce packages to delete Docker itself."
