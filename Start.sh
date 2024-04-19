#!/bin/bash
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
STANDARD_COLOR='\033[0m'
echo -e "${CYAN}################################${STANDARD_COLOR}"
echo -e "${CYAN}#|        Interactives         |${STANDARD_COLOR}"
echo -e "${CYAN}#|        Start script         |${STANDARD_COLOR}"
echo -e "${CYAN}#|           gcloud            |${STANDARD_COLOR}"
echo -e "${CYAN}################################${STANDARD_COLOR}"

source ./CONFIG.txt
gitlab_url="https://${gitlab_username}:${gitlab_token}@gitlab.com/kdg-ti/integratieproject-1/202324/18_interactives/development.git"
echo -e "${YELLOW}gcloud installed?${STANDARD_COLOR}" 
if (find gcloud --version >> /dev/null); then
    echo -e " ${GREEN}gcloud is installed${STANDARD_COLOR}"
else
    echo  -e  " ${RED}gcloud sdk is not installed please install install it before running this script${STANDARD_COLOR}"
    exit 1
fi
echo -e "${CYAN}-----Starting the deployment-----${STANDARD_COLOR}"
echo -e "${YELLOW}gcloud project configured?${STANDARD_COLOR}"
if (gcloud config list --format='value(core.project)' >>/dev/null); then
    echo -e " ${GREEN}gcloud project is configured${STANDARD_COLOR}"
else
    echo  -e  " ${RED}gcloud sdk is not configured please configure it before running this script${STANDARD_COLOR}"
    exit 1
fi
gcloud compute instances delete test --quiet
gcloud config set project $PROJECT_ID
gcloud config set compute/zone $ZONE
gcloud compute instance-groups unmanaged delete "$(gcloud compute instance-groups list --format="value(name)")"
gcloud compute instance-groups unmanaged create lb-backend --zone=$ZONE

gcloud compute instances create test \
  --image-project=debian-cloud \
  --image-family=debian-12 \
  --machine-type=e2-medium \
  --metadata=startup-script="#!/bin/bash
                             source ./CONFIG.txt
                             sudo apt-get install -y git
                             wget https://packages.microsoft.com/config/debian/10/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
                             sudo dpkg -i packages-microsoft-prod.deb
                             rm packages-microsoft-prod.deb
                             sudo apt-get update -y
                             sudo apt-get install -y nodejs                             
                             sudo apt-get install -y npm
                             sudo apt-get install -y apt-transport-https              
                             sudo apt-get update -y
                             sudo apt-get install -y dotnet-runtime-7.0
                             sudo apt-get install -y dotnet-sdk-7.0 
                             echo 'export PATH=\$PATH:/usr/share/dotnet' >> ~/.bashrc
                             git clone ${gitlab_url}
                             cd /development/UI_MVC/
                             npm install npm@latest -g
                             npm install -D webpack-cli 
                             npm install webpack
                             HOME=/
                             export DB_DB=${DB_DB}
                             export DB_HOST=${DB_HOST}
                             export DB_PASS=${DB_PASS}
                             export DB_USER=${DB_USER}
                             export Environment=ASPNETCORE_ENVIRONMENT=Production
                             dotnet publish -c Release -o /publish
                             sudo mkdir -p /var/www/app
                             sudo chown -R www-data:www-data /var/www/app
                             sudo cp -r /publish/* /var/www/app
                             touch kestrel-app.service
                             cat <<EOF>> kestrel-app.service
                             [Unit]
                             Description=Cloud Demo ASP.NET app
                             [Service]
                             WorkingDirectory=/var/www/app
                             ExecStart=/usr/bin/dotnet /var/www/app/UI_MVC.MvcCore.dll
                             Restart=always
                             Environment=ASPNETCORE_ENVIRONMENT=Development
                             DB_DB=${DB_DB}
                             DB_HOST=${DB_HOST}
                             DB_PASS=${DB_PASS}
                             DB_USER=${DB_USER}
                             Environment=ASPNETCORE_URLS=http://localhost:5000
                             [Install]
                             WantedBy=multi-user.target
                             EOF
                             sudo mv kestrel-app.service /etc/systemd/system/
                             sudo systemctl daemon-reload
                             sudo systemctl start kestrel-app
                             dotnet /publish/UI_MVC.dll" 
                             
                             


#gcloud compute firewall-rules delete loadbalancer-backend --quiet
#gcloud compute instance-groups unmanaged add-instances lb-backend --instances test
#
#gcloud compute http-health-checks create lb-health --check-interval 5s --unhealthy-threshold 2  --request-path /health --port 5000
#
#gcloud compute instance-groups set-named-ports lb-backend --named-ports=http:5000
#
#gcloud compute backend-services create lb-backend --http-health-checks lb-health --port-name http --protocol HTTP --global
#
#gcloud compute backend-services add-backend lb-backend --instance-group lb-backend --global --instance-group-zone "$(gcloud config get-value compute/zone)" 
#
#gcloud compute url-maps create lb-map --default-service lb-backend
#
#gcloud compute target-http-proxies create lb-proxy --url-map lb-map
#
#gcloud compute forwarding-rules create lb-frontend --global --target-http-proxy lb-proxy --ports 80
#
#gcloud compute firewall-rules create loadbalancer-backend --source-ranges '130.211.0.0/22,10.0.0.0/8' --target-tags loadbalancer-backend --allow tcp:80,tcp:5000 
#
#gcloud compute forwarding-rules describe lb-frontend --global --format 'value(IPAddress)'
