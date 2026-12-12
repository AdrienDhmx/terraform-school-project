#!/bin/bash -xe
# Phase 3 : web server launched by the Auto Scaling group.
# The database credentials are read from AWS Secrets Manager (secret "Mydbsecret")
# through the instance role, so nothing sensitive is stored here.
apt update -y
apt install -y nodejs npm unzip wget
wget https://aws-tc-largeobjects.s3.us-west-2.amazonaws.com/CUR-TF-200-ACCAP1-1-91571/1-lab-capstone-project-1/code.zip -P /home/ubuntu
cd /home/ubuntu
unzip code.zip -x "resources/codebase_partner/node_modules/*"
cd resources/codebase_partner
npm install aws aws-sdk

# Run the app as a systemd service: started at boot and restarted if it crashes
cat > /etc/systemd/system/webapp.service <<'UNIT'
[Unit]
Description=Student records web app
After=network-online.target
Wants=network-online.target

[Service]
WorkingDirectory=/home/ubuntu/resources/codebase_partner
Environment=APP_PORT=80
ExecStart=/usr/bin/npm start
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now webapp
