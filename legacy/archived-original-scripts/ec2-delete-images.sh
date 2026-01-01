#!/bin/bash

#this script is to delete all images from specific date.
SCRIPT_NAME=`basename $0`
OLD_DATE=`date +%F ` 
##--date '7 days ago'
###########functions#############
#get ami id by date

function getimg_id()
{
	aws ec2 describe-images  --filter "Name=name,Values=*$OLD_DATE*" | grep ImageId | cut -d'"' -f4
}
#################################




getimg_id > imgid.txt

while IFS='' read -r imgid
        do
        export IMAGEID=$imgid
		aws ec2 deregister-image --image-id $IMAGEID
		done <imgid.txt
		
#mail -s "Backup-Resaults"  yarivh@salestechsrv.com </opt/sysadmin/backup/
#rm -rf imgid.txt
