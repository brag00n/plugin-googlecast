#!/bin/bash
# Installation des dépendances de googlecast dans un environnement virtuel Python (venv).
# - Format de log et principe repris de plugin-jeemcp / plugin-blea (resources/install_apt.sh).
# - Rien n'est installé avec "pip3" au niveau système (compatible Debian 12+ / PEP 668).
# - Le venv est SUPPRIMÉ puis recréé à chaque lancement (relance = environnement propre).
# - Les versions sont figées dans requirements-venv.txt (voir le commentaire de ce fichier : protobuf).

export PROGRESS_FILE=/tmp/dependancy_googlecast_in_progress
if [ ! -z $1 ]; then
	PROGRESS_FILE=$1
fi

# Ancien système (sans EXTERNALLY-MANAGED, avant Debian 12) : script d'origine du plugin, inchangé.
# Le venv n'est utilisé que sur les systèmes récents où pip3 système est refusé (PEP 668).
if ! ls /usr/lib/python3*/EXTERNALLY-MANAGED >/dev/null 2>&1; then
	echo "Ancien système détecté (pas de EXTERNALLY-MANAGED) : installation d'origine (resources/install_legacy.sh)"
	exec /bin/bash "$(dirname "${BASH_SOURCE[0]}")/install_legacy.sh" "$@"
fi

RESOURCES_PATH=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
VENV=${GOOGLECAST_VENV:-/opt/googlecast-venv}
PYTHON=${VENV}/bin/python3

GLOBAL_ERROR=0
#~ Initialize and ckeck
#----------------------
set -o pipefail  # trace ERR through pipes
set -o errtrace  # trace ERR through 'time command' and other functions

# Vérifie le code retour d'une étape, cumule l'erreur (sans s'arrêter) et met à jour la progression.
CHECK_STATUS(){
	ERROR=$1;
	PROGRESS=$2
	MESS_OK="--> Done without issue detected"
	MESS_ERROR="--> Done with some error detected. Please fix them and relaunch the install"
	if [[ $ERROR -eq 0 ]]; then
		log INFO "${MESS_OK}";
	else
		if [[ $GLOBAL_ERROR -eq 0 ]]; then GLOBAL_ERROR=$ERROR; fi
		log ERROR "${MESS_ERROR}. error code=$ERROR";
	fi
	# Écrit la progression (0-100) SEULEMENT si une valeur est fournie.
	if [[ -n $PROGRESS ]]; then echo $PROGRESS > ${PROGRESS_FILE}; fi
	return $ERROR
}

# Met à jour le fichier de progression (0-100) lu par Jeedom pour la barre.
SET_PROGRESS(){
	echo "$1" > ${PROGRESS_FILE}
}

function log (){
	STATUS=$?
	if [[ -z $app_installer_log_level ]]
	then
		typeset loglevel=100
	else
		levelnum $app_installer_log_level
		typeset loglevel=$?
	fi

	levelnum $1
	typeset msglevel=$?

	# Manage Color
	local color_ok="\x1b[32m"
	local color_bad="\x1b[31m"
	local color="${color_bad}"
	if [ "${1}" = "DEBUG" ] || [ "${1}" = "INFO" ] || [ "${1}" = "WARN" ]; then
		color="${color_ok}"
	fi
	local color_reset="\x1b[0m"
	if [[ "${TERM}" != "xterm" ]]; then
		# Don't use colors on pipes or non-recognized terminals
		color=""; color_reset=""
	fi

	if [[ $msglevel -le $loglevel ]]
	then
		echo -e "$(date +"%Y%m%d-%H:%M:%S") ${color}$(printf "[%4s]" ${1})${color_reset} $2"
	fi
	return $STATUS
}

#------------------------------------------------------------------------------
#~ Function usage    : <unix command> | logPipe <LogLevelText>
#~ Function Desc     : E.g. output : 20160920-16:07:13 [    DEBUG] HELLO
#------------------------------------------------------------------------------
function logPipe {
	while read line ; do
		log "$1" "$line"
	done
	return 0
}

#------------------------------------------------------------------------------
#~ Function usage    : levelnum <LogLevelText>
#~ Input parameter   : <loglevelText>: value in {DEBUG|INFO|WARN|<other Text (like "ERROR")>}
#------------------------------------------------------------------------------
function levelnum {
	case $1 in
		DEBUG )
			return 3 ;;
		INFO )
			return 2 ;;
		WARN )
			return 1 ;;
		* )
			return 0 ;;
	esac
	return 0
}

# Termine le script : code retour = première erreur rencontrée (0 si aucune).
function FINISH {
	rm -f ${PROGRESS_FILE}
	# exit (et non return) : l'arrêt anticipé doit réellement stopper le script
	exit $GLOBAL_ERROR
}

touch ${PROGRESS_FILE}
echo 0 > ${PROGRESS_FILE}

log INFO  "======================================================="
log INFO  "=           Dependencies installation STARTED"
log INFO  "======================================================="
log DEBUG  "progress file: $PROGRESS_FILE"
log DEBUG  "Curent dir: $(pwd)"
log DEBUG  "RESOURCES_PATH=${RESOURCES_PATH}"
log DEBUG  "VENV=${VENV}"
log INFO " "
log INFO "-- Current OS version :"
lsb_release -d 2>&1 |logPipe INFO
export DEBIAN_FRONTEND=noninteractive

log INFO " "
log INFO "=== Update repository references:"
SET_PROGRESS 5
sudo apt-get update 2>&1 |logPipe INFO
CHECK_STATUS $? 10

log INFO " "
log INFO "======== Install linux packages (python3, venv, sox, TTS, ffmpeg):"
SET_PROGRESS 15
sudo apt-get install -y python3 python3-dev python3-venv python3-pip build-essential sox libttspico-utils 2>&1 |logPipe INFO
CHECK_STATUS $? 30
log INFO "---- Installation of libav/ffmpeg libraries:"
if [ $(apt-cache search --names-only '^ffmpeg$' | wc -l) -eq 1 ]; then
	sudo apt-get install -y ffmpeg 2>&1 |logPipe INFO
else
	sudo apt-get install -y libav-tools libavcodec-extra 2>&1 |logPipe INFO
fi
CHECK_STATUS $? 40

log INFO " "
log INFO "======== Init python virtual environment (${VENV}):"
SET_PROGRESS 42
# Un démon googlecast qui tourne garde le venv ouvert : on l'arrête avant de le supprimer.
if pgrep -f "[g]ooglecast.py" >/dev/null 2>&1; then
	log INFO "---- Stop running googlecast daemon:"
	# "[g]ooglecast.py" : le motif ne correspond pas à la ligne de commande de ce pkill (ni de son sudo)
	sudo pkill -f "[g]ooglecast.py" 2>&1 |logPipe INFO
	sleep 2
fi
# Remove old virtual environment if exists (env propre à chaque install)
if [ -d "${VENV}" ]; then
	log INFO "---- Remove old virtual environment:"
	sudo rm -rf ${VENV} 2>&1 |logPipe INFO
	CHECK_STATUS $? 44
fi
log INFO "---- Create virtual environment:"
sudo python3 -m venv ${VENV} 2>&1 |logPipe INFO
CHECK_STATUS $? 48
if [ ! -x ${PYTHON} ]; then
	# Sans venv, aucune des étapes suivantes n'a de sens
	log ERROR "Virtual environment ${VENV} not created: install stopped"
	if [[ $GLOBAL_ERROR -eq 0 ]]; then GLOBAL_ERROR=1; fi
	FINISH
fi

log INFO " "
log INFO "======== Upgrade pip, wheel, setuptools (in venv):"
SET_PROGRESS 52
sudo ${PYTHON} -m pip install --upgrade pip wheel setuptools 2>&1 |logPipe INFO
CHECK_STATUS $? 58

log INFO " "
log INFO "======== Install Python libraries from requirements-venv.txt (in venv):"
SET_PROGRESS 60
sudo ${PYTHON} -m pip install -r ${RESOURCES_PATH}/requirements-venv.txt 2>&1 |logPipe INFO
CHECK_STATUS $? 90

log INFO " "
log INFO "======== Check python modules (in venv):"
SET_PROGRESS 92
sudo ${PYTHON} -c "import requests, click, bs4, six, tqdm, websocket, zeroconf, casttube, google.protobuf; print('all modules import OK')" 2>&1 |logPipe INFO
CHECK_STATUS $? 95
log INFO "---- Check bundled protobuf files (pychromecast):"
(cd ${RESOURCES_PATH} && sudo ${PYTHON} -c "import pychromecast.pychromecast.cast_channel_pb2; print('pb2 files import OK')" 2>&1 |logPipe INFO)
CHECK_STATUS $? 97

log INFO " "
log INFO "======== List python dependencies installed (venv)"
SET_PROGRESS 98
sudo ${PYTHON} -m pip list 2>&1 |egrep -i "protobuf|zeroconf|requests|casttube|click|bs4|six|tqdm|websocket" |logPipe INFO
log INFO  "======================================================="
if [[ $GLOBAL_ERROR -eq 0 ]]; then
	log INFO  "=            Dependencies installation DONE"
else
	log ERROR "=      Dependencies installation DONE WITH ERRORS (code=$GLOBAL_ERROR)"
fi
log INFO  "======================================================="
SET_PROGRESS 100
FINISH
