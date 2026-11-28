#!/bin/bash
# Mise à jour légère des dépendances de googlecast, dans le venv (créé par install.sh).
# $1 = dossier resources du plugin
VENV=${GOOGLECAST_VENV:-/opt/googlecast-venv}
PYTHON=${VENV}/bin/python3

if [ -x ${PYTHON} ]; then
    echo "-- Updating requirements :"
    echo $(sudo ${PYTHON} -m pip install -r $1/requirements.txt)
else
    echo "Error: virtual environment ${VENV} not found, launch the dependencies installation first."
fi
