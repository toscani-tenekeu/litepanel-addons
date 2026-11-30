#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
docker version --format 'Docker {{.Server.Version}}'; docker compose version
echo; docker system df
echo; echo "Volumes:"; docker volume ls --format '  {{.Name}}'
