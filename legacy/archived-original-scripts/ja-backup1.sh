#!/bin/bash


#Function to get instance-ID
function getinst_id()
{
        aws ec2 describe-instances --filters "Name=tag-key,Values=BACKUP" "Name=tag-value,Values=ON" | grep InstanceId | cut -d'"' -f4
}


#function to get instnace-name

function getinst_name()
{
        aws ec2 describe-instances --filters "Name=tag-key,Values=BACKUP" "Name=tag-value,Values=ON" --output text --query 'Reservations[].Instances[].Tags[?Key==`Name`].Value'
}

getinst_id >> id.txt
getinst_name >> name.txt
paste -d " " id.txt name.txt >input.txt
        while IFS='' read -r line
        do
          export INSTID=$(echo $line | cut -d" " -f1)>>output.txt
          export INSTNAME=$(echo $line | cut -d" " -f2)>>output.txt
          aws ec2 create-image --instance-id "$INSTID"  --name " "$INSTNAME" `date +%F_%H.%M` "  --no-reboot >> output.txt
        done<input.txt
rm -rf name.txt id.txt
mail -s "Backup-Resaults"  amihai@yhabani.com </opt/sysadmin/backup/output.txt
rm -rf output.txt
