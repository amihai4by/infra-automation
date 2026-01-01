#!/bin/bash
# ******************************************
# Program: ELK Stack on docker Installation Script
# Developer: AMIhai
# Date: 14-05-19
# ******************************************

sudo docker pull elasticsearch
sudo docker pull logstash
sudo docker pull kibana
mkdir esdata
sudo docker run -d --name elasticsearch -v "$PWD/esdata":/usr/share/elasticsearch/data -p 9200:9200 elasticsearch
f624c4ea0f532b8022d948befdb81299e08c57e3e3e50c75976f66366ec423a8
test: exist_docker=$(sudo docker ps)
## if exist continue else exit 1 -m "no docker installed" 
test: exist
sudo docker logs elasticsearch
test: curl http://localhost:9200/
mkdir -p logstash/conf.d/
 with this content:
 echo "input {
    file {
        type => "test"
        path => [
            "/host/var/log/test.log"
            ]
    }
}" >> logstash/conf.d/input.conf
test : read input.conf ; wait 

echo 'output {
    elasticsearch {
        host => ["localhost"]
        protocol => "http"
    }
}' >>logstash/conf.d/output.conf
test : read output.conf ; wait 

mkdir -p var/log
## Start our logstash docker container. It will watch the <code>test.log</code> file from the <code>var/log</code> directory we just created.</li>
sudo docker run -d --name logstash -v $PWD/logstash/conf.d:/etc/logstash/conf.d:ro -v $PWD/var/log:/host/var/log --net host logstash logstash -f /etc/logstash/conf.d --debug
## We've used the <code>--debug</code> flag so we can check logstash's start up processes and watch for any errors:</li>
sudo docker logs -f logstash
echo 101 &gt; var/log/test.log
curl localhost:9200/logstash-*/_search?pretty=true
##<pre><code>{
sudo docker run -d --name kibana -p 5601:5601 -e ELASTICSEARCH_URL=http://localhost:9200 --net host kibana
#<p><code>echo 201 &gt;&gt; var/log/test.log</code></p>
#<p>Now back in Kibana after 5 or less seconds we should see the <code>201</code> log entry.</p>
## Pin the docker images you are using to a specific version eg: <code>sudo docker pull logstash:1.5.2
