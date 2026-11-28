#!/bin/bash
# Mise à jour légère des dépendances de googlecast, dans le venv (créé par install.sh).
# $1 = dossier resources du plugin
# Ancien système (sans EXTERNALLY-MANAGED, avant Debian 12) : mise à jour d'origine du plugin.
if ! ls /usr/lib/python3*/EXTERNALLY-MANAGED >/dev/null 2>&1; then
    exec /bin/bash "$(dirname "${BASH_SOURCE[0]}")/update_legacy.sh" "$@"
fi

VENV=${GOOGLECAST_VENV:-/opt/googlecast-venv}
PYTHON=${VENV}/bin/python3

if [ -x ${PYTHON} ]; then
    echo "-- Updating requirements :"
    echo $(sudo ${PYTHON} -m pip install -r $1/requirements-venv.txt)
else
    echo "Error: virtual environment ${VENV} not found, launch the dependencies installation first."
fi
