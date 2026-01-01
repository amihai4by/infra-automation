#!/bin/bash
#
################################################################
#
# Global Variables
#
################################################################
SCRIPT_NAME=`basename $0`
ALARM_STATE=""
SERVER_URL=""
API_KEY=""
TIME_DIFF=""
STREAM_ID=""
EXIT_CODE=""
################################################################
#
# Functions
#
################################################################
function write_log
{
	logger -p local1.info -t ${SCRIPT_NAME} "$*"
}
################################################################
function check_if_already_run
{
	PID=$$
        TMP=`pgrep -f ${SCRIPT_NAME}`
        if [ "${TMP}" != "${PID}" ] 
		then
		write_log "${SCRIPT_NAME} is already running"
                exit 0;
        fi
}
################################################################
function err_handle
{
	ERR=$1
	COMMAND=$2
	if [ ${ERR} = 0 ]
	then
		write_log "command ${COMMAND} completed successfully"
	else
		write_log "Error: command ${COMMAND} failed with error code=${ERR}"
		exit 2
	fi
}

#######################################################################################################
function get_streams_jq() 
{
	curl -u $(USER):$(PASSWORD) http://$(SERVER_URL):12900/streams/$(STREAM_ID)/alerts/check > /tmp/tmp-alerts
	ALERT_STATUS=$(jq .total_triggered /tmp/tmp-alerts)
	EXIT_CODE=$?
	
}
#######################################################################################################
################################################################
#
# Main
#
################################################################
while getopts g:t:s:z: flag; do
  case $flag in
    g)
	SERVER_URL=$OPTARG
      ;;
    t)
	TIME_DIFF=$OPTARG
      ;;
    s)
	STREAM_ID=$OPTARG
      ;;
    z)
	ALARM_STATE=$OPTARG
      ;;
  esac
done
get_streams_jq ()

if  [ALERT_STATUS eq 0]; then
	echo "Alarm:OFF - Stream:${STREAM_ID}"
else
	echo "Alarm:ON - Stream:${STREAM_ID}"
fi
	