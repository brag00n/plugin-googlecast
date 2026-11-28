#!/bin/bash
# Vérifie les dépendances de googlecast dans le venv (créé par install.sh).
# Affiche "ok" ou "nok" (lu par googlecast::dependancy_info()).
# Ancien système (sans EXTERNALLY-MANAGED, avant Debian 12) : vérification d'origine du plugin.
if ! ls /usr/lib/python3*/EXTERNALLY-MANAGED >/dev/null 2>&1; then
    exec /bin/bash "$(dirname "${BASH_SOURCE[0]}")/install_check_legacy.sh" "$@"
fi

VENV=${GOOGLECAST_VENV:-/opt/googlecast-venv}
PYTHON=${VENV}/bin/python3

if [ ! -x ${PYTHON} ]; then
    echo "nok"
    exit 0
fi

# Les 8 bibliothèques exigées par le démon, importées dans le venv
if ${PYTHON} -c "import requests, click, bs4, six, tqdm, websocket, zeroconf, casttube, google.protobuf" >/dev/null 2>&1; then
    echo "ok"
else
    echo "nok"
fi
exit 0
