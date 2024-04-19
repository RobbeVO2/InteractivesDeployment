#!/bin/bash
#source ./CONFIG.txt
#wget https://packages.microsoft.com/config/debian/10/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
#sudo dpkg -i packages-microsoft-prod.deb
#sudo apt update
#sudo apt-get install -y apt-transport-https
#sudo apt-get update
#sudo apt-get install -y dotnet-sdk-7.0
#sudo apt-get install -y git
#git clone https://@gitlab.com/kdg-ti/integratieproject-1/202324/18_interactives/development.git
#dotnet run .
#

cat <<EOF>> kestrel-app.service
[Unit]
Description=Cloud Demo ASP.NET app
[Service]
WorkingDirectory=/var/www/app
ExecStart=/usr/bin/dotnet /var/www/app/UI_MVC.MvcCore.dll
Restart=always
Environment=ASPNETCORE_ENVIRONMENT=Development
Environment=DB_DB=${DB_DB}
Environment=DB_HOST=${DB_HOST}
Environment=DB_PASS=${DB_PASS}
Environment=DB_USER=${DB_USER}
Environment=ASPNETCORE_URLS=http://localhost:5000
[Install]
WantedBy=multi-user.target
EOF

sudo mv kestrel-app.service /etc/systemd/system/