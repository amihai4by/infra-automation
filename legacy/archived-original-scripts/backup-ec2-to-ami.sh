#!/bin/bash
SCRIPT_NAME=`basename $0`

################################################################
function write_log
{
	logger -p local1.info -t ${SCRIPT_NAME} "$*"
}
################################################################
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

#Function to get instance-ID
function getinst_id()
{
        aws ec2 describe-instances --filters "Name=tag-key,Values=BACKUP" "Name=tag-value,Values=ON" | grep InstanceId | cut -d'"' -f4
}
################################

#function to get instnace-name

function getinst_name()
{
        aws ec2 describe-instances --filters "Name=tag-key,Values=BACKUP" "Name=tag-value,Values=ON" --output text --query 'Reservations[].Instances[].Tags[?Key==`Name`].Value'
}
#################################
getinst_id >> id.txt
getinst_name >> name.txt
paste -d " " id.txt name.txt >input.txt
        while IFS='' read -r line
        do
          export INSTID=$(echo $line | cut -d" " -f1)
          export INSTNAME=$(echo $line | cut -d" " -f2)
	  aws ec2 create-image --instance-id "$INSTID"  --name " "$INSTNAME" `date +%F_%H.%M` "  --no-reboot >> output.txt
        done<input.txt
#######regulation for resaults and clean up######
jq .ImageId output.txt >imageid.txt
paste -d " " input.txt imageid.txt > resaults.txt
mail -s "Backup-Resaults"  yarivh@salestechsrv.com </opt/sysadmin/backup/resaults.txt

rm -rf name.txt id.txt
rm -rf output.txt
rm -rf input.txt
rm -rf resaults.txt
