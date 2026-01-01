#!/bin/bash
SCRIPT_NAME=`basename $0`
SG=Incapsula_IPs
SGID=sg-5bf1c93e
PORT=80
VPC=vpc-ef41878a
##function to get incapsula ip####

function get_inc_ip ()
{
	curl -k -s --data "resp_format=text" https://my.incapsula.com/api/integration/v1/ips
}

####################################

get_inc_ip >list-ip.txt


while IFS='' read -r incip
        do
        export INCIP=$incip
		aws ec2 authorize-security-group-ingress --group-id $SGID --protocol tcp --port 80 --cidr $INCIP 
		aws ec2 authorize-security-group-ingress --group-id $SGID --protocol tcp --port 443 --cidr $INCIP 
		done <list-ip.txt







