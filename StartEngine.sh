#!/bin/bash
gcloud secrets versions access 1 --secret="env_vars" > /env_vars
gcloud secrets versions access 1 --secret="service-account-key" > /key.json
curl -sSO https://dl.google.com/cloudagents/add-google-cloud-ops-agent-repo.sh
bash add-google-cloud-ops-agent-repo.sh --also-install
source /env_vars
if(find /publish/UI_MVC.dll); then
echo Application already exists \"
systemctl start phygital.service
exit 0
else
apt-get install -y git
wget https://packages.microsoft.com/config/debian/10/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
dpkg -i packages-microsoft-prod.deb
rm packages-microsoft-prod.deb
 apt-get update -y
 apt-get install -y nodejs                             
 apt-get install -y npm
 apt-get install -y apt-transport-https              
 apt-get update -y
 apt-get install -y dotnet-runtime-7.0
 apt-get install -y dotnet-sdk-7.0 
echo 'export PATH=\$PATH:/usr/share/dotnet' >> ~/.bashrc
useradd -m phygital
echo $gitlab_url
git clone -b $GITLAB_BRANCH $gitlab_url
cd /development/UI_MVC/
npm install npm@latest -g
cd /development/UI_MVC/ClientApp
echo 'npm install'
npm install
cd /development/UI_MVC/
npm install -D webpack-cli -g  
npm install webpack -g
npm i ts-loader --save-dev -g
npm i chart.js -g
npm install chartjs-plugin-datalabels -g
npm i @microsoft/signalr -g
npm install @google/generative-ai -g

export DOTNET_CLI_HOME=/
DB_DB=$DB_DB >> /root/.bashrc
DB_HOST=$DB_HOST  >> /root/.bashrc
DB_PASS=$DB_PASS >> /root/.bashrc
DB_USER=$DB_USER >> /root/.bashrc
cd /development/UI_MVC/
dotnet publish  UI_MVC.csproj -c Release -o /publish

mkdir -p /var/www/phygital
chown -R www-data:www-data /var/www/phygital
cp -r /publish /var/www/phygital

cat <<'END_OF_UNIT_FILE' | sudo tee /etc/systemd/system/phygital.service > /dev/null
[Unit]
Description=.NET App

[Service]
WorkingDirectory=/development/UI_MVC/
ExecStart=/usr/bin/dotnet /var/www/phygital/publish/UI_MVC.dll
Restart=always
Type=idle
# Restart service after 10 seconds if it crashes
RestartSec=10
SyslogIdentifier=phygital
User=phygital
Environment=ASPNETCORE_ENVIRONMENT=Production
Environment=ASPNETCORE_URLS=http://0.0.0.0:5000
EnvironmentFile=/env_vars
Environment=GOOGLE_APPLICATION_CREDENTIALS=/key.json

[Install]
WantedBy=multi-user.target
END_OF_UNIT_FILE

systemctl daemon-reload
systemctl enable phygital.service
systemctl start phygital.service
fi                                
