#!/bin/bash
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
STANDARD_COLOR='\033[0m'
echo -e "${CYAN}################################${STANDARD_COLOR}"
echo -e "${CYAN}|         Interactives         |${STANDARD_COLOR}"
echo -e "${CYAN}|         Start script         |${STANDARD_COLOR}"
echo -e "${CYAN}|            gcloud            |${STANDARD_COLOR}"
echo -e "${CYAN}################################${STANDARD_COLOR}"

function checkerror() {
    if [ $? -ne 0 ]; then
        echo -e "${RED}Error occured${STANDARD_COLOR}"
        countErros=$((countErros+1))
    fi
}
function show_menu() {
    echo -e "${CYAN}---------Menu---------${STANDARD_COLOR}"
    echo -e "${CYAN}------instances-------${STANDARD_COLOR}"
    echo -e "${CYAN}1. Setup infrastructure${STANDARD_COLOR}"
    echo -e "${CYAN}2. Delete infrastructure${STANDARD_COLOR}"
    echo -e "${CYAN}3. Delete infrastructure without db${STANDARD_COLOR}"
    echo -e "${CYAN}4. Update instances${STANDARD_COLOR}"
    echo -e "${CYAN}-------database-------${STANDARD_COLOR}"
    echo -e "${CYAN}5. Create backup${STANDARD_COLOR}"
    echo -e "${CYAN}6. Restore backup${STANDARD_COLOR}"
    echo -e "${CYAN}7. Exit${STANDARD_COLOR}"
    read -p "Enter your choice: " choice
    case $choice in
        1) setup_infrastructure;;
        2) delete_infrastructure;;
        3) delete_infrastructure --no-db;;
        4) Update_instances;;
        5) create_backup;;
        6) restore_backup;;
        7) exit 0;;
        *) echo -e "${RED}Invalid choice${STANDARD_COLOR}";;
    esac
}

function checks() {
     if (find gcloud --version >> /dev/null); then
            echo -e " ${GREEN}gcloud is installed${STANDARD_COLOR}"
        else
            echo  -e  " ${RED}gcloud sdk is not installed please install install it before running this script${STANDARD_COLOR}"
            exit 1
        fi
        if (gcloud services list --enabled | grep -q cloudresourcemanager)then
            echo -e " ${GREEN}cloudresourcemanager.googleapis.com is enabled${STANDARD_COLOR}"
        else
            echo -e " ${RED}cloudresourcemanager.googleapis.com is not enabled${STANDARD_COLOR}"
            echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
            gcloud services enable cloudresourcemanager.googleapis.com
            echo -e "${GREEN}cloudresourcemanager.googleapis.com is enabled${STANDARD_COLOR}"
        fi
        if(gcloud services list --enabled | grep -q sqladmin.googleapis.com); then
            echo -e " ${GREEN}sqladmin.googleapis.com is enabled${STANDARD_COLOR}"
        else
            echo -e " ${RED}sqladmin.googleapis.com is not enabled${STANDARD_COLOR}"
            echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
            gcloud services enable sqladmin.googleapis.com
            echo -e "${GREEN}sqladmin.googleapis.com is enabled${STANDARD_COLOR}"
        fi
        
        if(gcloud services list --enabled | grep -q compute.googleapis.com); then
            echo -e " ${GREEN}compute.googleapis.com is enabled${STANDARD_COLOR}"
        else
            echo  -e  " ${RED}compute.googleapis.com is not enabled${STANDARD_COLOR}"
            echo -e echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
            gcloud services enable compute.googleapis.com
            echo -e "${GREEN}compute.googleapis.com is enabled${STANDARD_COLOR}"
        fi
        PROJECT_NUMBER=$(gcloud config get-value project)
        SERVICE_ACCOUNT=$(gcloud iam service-accounts list --project="$PROJECT_NUMBER" --quiet | grep "Compute Engine" | cut -d ' ' -f 7) 
        gcloud projects add-iam-policy-binding ${PROJECT_NUMBER} \
                    --member=serviceAccount:$SERVICE_ACCOUNT \
                    --role="roles/secretmanager.admin" --quiet >> /dev/null
        
        
#        gcloud projects get-iam-policy "$(gcloud config list --format="value(core.project)")" --flatten="bindings[].members" --format='table(bindings.role)' | grep -q roles/cloudsql.admin
        
        gcloud projects add-iam-policy-binding "$( gcloud config list --format="value(core.project)")" \
            --member=user:"$( gcloud config list --format="value(core.account)")" \
            --role=roles/cloudsql.admin \
            --quiet >> /dev/null

        
}

function setup_infrastructure() {
    countErros=0
    source ./CONFIG.txt
    after_https=$(echo $GITLAB_URL| grep -oP '(?<=https://).*')
    gitlab_url="https://${GITLAB_USERNAME}:${GITLAB_TOKEN}@${after_https}"
    
    echo -e "${YELLOW}gcloud installed?${STANDARD_COLOR}" 
    checks
    echo -e "${CYAN}-----Starting the deployment-----${STANDARD_COLOR}"
    echo -e "${YELLOW}gcloud project configured?${STANDARD_COLOR}"
    if (gcloud config list --format='value(core.project)' >>/dev/null); then
        echo -e " ${GREEN}gcloud project is configured${STANDARD_COLOR}"
    else
        echo  -e  " ${RED}gcloud sdk is not configured please configure it before running this script${STANDARD_COLOR}"
        exit 1
    fi
    echo -e "${CYAN} Creating the database${STANDARD_COLOR}"
    if(gcloud sql instances list --format="value(name)" | grep -q $DB_NAME); then
        echo -e "${YELLOW}Database already exists${STANDARD_COLOR}"
    else
        echo -e "${YELLOW}Creating database${STANDARD_COLOR}"
        gcloud sql instances create "$DB_NAME" --database-version="$DB_TYPE" --tier="$DB_ENGINE_TYPE" --region="$REGION" --root-password="$DB_PASS" --authorized-networks="0.0.0.0/0"
    fi
     
    gcloud redis instances create $REDIS_NAME --tier=basic --size=1 --region=$REGION --redis-version=redis_7_0 --network="$(gcloud compute networks list --uri | grep -oP '(?<=/compute/v1/).+')" --zone=$ZONE --connect-mode=DIRECT_PEERING --display-name=$REDIS_NAME
    DB_HOST=\"$(gcloud sql instances describe $DB_NAME --format="value(ipAddresses.ipAddress)" | cut -d ';' -f 1)\"
    REDISCONNECT="$(gcloud redis instances describe $REDIS_NAME --region=$REGION --format="value(host)")":"$(gcloud redis instances describe $REDIS_NAME --region=$REGION --format="value(port)")"
    if(gcloud compute instance-templates list --format="value(name)" | grep -q $TEMPLATE_NAME)
    then
    gcloud compute instance-templates delete $TEMPLATE_NAME  --quiet 
    fi
    # create service account
    gcloud iam service-accounts create $SERVICE_ACCOUNT_BUCKET_NAME \
    --display-name="${SERVICE_ACCOUNT_BUCKET_NAME}" &> /dev/null
    gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
    --role="roles/storage.admin" &> /dev/null
    
    gcloud storage buckets create gs://${BUCKET_NAME} --no-public-access-prevention --location="$REGION" --storage-class=STANDARD &> /dev/null
        gcloud storage buckets add-iam-policy-binding gs://${BUCKET_NAME} --member=allUsers --role=roles/storage.objectViewer --quiet &> /dev/null
            gcloud storage buckets update --clear-soft-delete gs://${BUCKET_NAME} --quiet &> /dev/null

    gcloud iam service-accounts keys create ./KEY.JSON \
        --iam-account="${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
        --quiet &> /dev/null
    gcloud secrets delete service-account-key --quiet &> /dev/null
    gcloud secrets delete env_vars --quiet &> /dev/null
    gcloud secrets create service-account-key --data-file=./KEY.JSON --quiet &> /dev/null
    echo "DB_HOST=$DB_HOST" > /tmp/env_vars.txt
    echo "DB_USER=$DB_USER" >> /tmp/env_vars.txt
    echo "DB_PASS=$DB_PASS" >> /tmp/env_vars.txt
    echo "DB_DB=$DB_DB" >> /tmp/env_vars.txt
    echo "REDISCONNECT=$REDISCONNECT" >> /tmp/env_vars.txt
    echo "gitlab_url=$gitlab_url" >> /tmp/env_vars.txt
    
    gcloud secrets create env_vars --data-file=/tmp/env_vars.txt &> /dev/null
    rm /tmp/env_vars.txt
    gcloud compute instance-templates create $TEMPLATE_NAME \
          --image-project=debian-cloud \
          --image-family=debian-12 \
          --machine-type=$MACHINE_TYPE \
          --scopes="https://www.googleapis.com/auth/cloud-platform" \
          --metadata-from-file="startup-script=./StartEngine.sh"
                               
    gcloud compute instance-groups managed create $INSTANCE_GROUP_NAME --zone=$ZONE --template=$TEMPLATE_NAME --size=2
    checkerror
    
    gcloud compute firewall-rules create allowhttps --action=ALLOW --rules=tcp:443,tcp:80,tcp:5000 --source-ranges=0.0.0.0/0 
    checkerror
    
    gcloud compute instance-groups managed set-autoscaling $INSTANCE_GROUP_NAME \
      --zone=$ZONE \
      --max-num-replicas 5 \
      --target-cpu-utilization 0.80 \
      --cool-down-period 450 
      
    checkerror
    
    gcloud compute http-health-checks create lb-health --check-interval 5s --unhealthy-threshold 2  --request-path /health --port 5000 
    checkerror
    
    gcloud compute instance-groups set-named-ports $INSTANCE_GROUP_NAME --named-ports=http:5000 --zone=$ZONE 
    checkerror
    
    gcloud compute backend-services create lb-backend --http-health-checks lb-health --port-name=http --protocol HTTP  --session-affinity=GENERATED_COOKIE --global 
    checkerror
    
    gcloud compute backend-services add-backend lb-backend --instance-group $INSTANCE_GROUP_NAME --global --instance-group-zone=$ZONE  --quiet
    checkerror
    
#    gcloud compute ssl-certificates create my-ssl-cert --domains "www.interactives.site" --global 
    gcloud compute url-maps create lb-map --default-service lb-backend 
    checkerror
    
#    gcloud compute target-http-proxies create lb-proxy-http --url-map lb-map
    gcloud compute target-https-proxies create lb-proxy --url-map lb-map \
    --ssl-certificates $SSL_CERT_NAME --ssl-policy=$SSL_POLICY_NAME 
    checkerror
    
    gcloud compute forwarding-rules create lb-frontend --global --target-https-proxy lb-proxy --ports=443 --address $LOADBALANCER_STATIC_ADDRESS_NAME 
    checkerror
    
    gcloud compute forwarding-rules describe lb-frontend --global --format 'value(IPAddress)'
    
    echo -e "${GREEN}Infrastructure setup completed${STANDARD_COLOR}"
    if (which ntfy &> /dev/null)
        then
        ntfy send -m "Infrastructure startup completed with ip \"$(gcloud compute forwarding-rules describe lb-frontend --global --format 'value(IPAddress)')\" and $countErros errors" robskigcloud
    fi
    
    countErros=0
    show_menu
}
function delete_infrastructure() {
  countErros=0
  checks
  gcloud secrets delete env_vars --quiet &> /dev/null
  source ./CONFIG.txt
    echo -e "${CYAN}-----Deleting the deployment-----${STANDARD_COLOR}"
    if [[ $* == *--no-db* ]]
    then
        echo -e "${YELLOW}Skipping the database deletion${STANDARD_COLOR}"
    else
    echo -e "${YELLOW}Deleting the database${STANDARD_COLOR}"
    gcloud redis instances delete $REDIS_NAME --region=$REGION --quiet &> /dev/null
    gcloud sql instances delete $DB_NAME  --quiet &> /dev/null
    checkerror
    fi
    #delete the bucket
    gcloud storage buckets delete gs://${BUCKET_NAME} --quiet &> /dev/null
    #delete the service account
    gcloud iam service-accounts delete "${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" --quiet &> /dev/null
    gcloud secrets delete service-account-key --quiet &> /dev/null
    gcloud secrets delete env_vars --quiet &> /dev/null
    echo -e "${YELLOW}Deleting lb frontend${STANDARD_COLOR}"
    gcloud compute forwarding-rules delete lb-frontend --global --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting lb proxy${STANDARD_COLOR}"
    gcloud compute target-https-proxies delete lb-proxy --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting lb map ${STANDARD_COLOR}"
    gcloud compute url-maps delete lb-map  --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting lb backend ${STANDARD_COLOR}"
    gcloud compute backend-services delete lb-backend --global --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting healthcheck ${STANDARD_COLOR}"
    gcloud compute http-health-checks delete lb-health  --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting instance-group ${STANDARD_COLOR}"
    gcloud compute instance-groups managed delete $INSTANCE_GROUP_NAME --zone=$ZONE --quiet &> /dev/null
    checkerror
    
    echo -e "${YELLOW}Deleting instance template ${STANDARD_COLOR}"
    gcloud compute instance-templates delete $TEMPLATE_NAME --quiet &> /dev/null
    checkerror
        
    echo -e "${YELLOW}Deleting firewall rules ${STANDARD_COLOR}"
    gcloud compute firewall-rules delete allowhttps --quiet &> /dev/null
    checkerror
    
    echo -e "$GREEN succesfully deleted $STANDARD_COLOR"
    
    if ( which ntfy  &> /dev/null)
    then
    echo "sending notification"
    ntfy send -m "Infrastructure deletion completed with $countErros errors" robskigcloud > /dev/null
    fi
    countErros=0
    show_menu
}
function Update_instances() {
  source ./CONFIG.txt
  gcloud compute instance-groups managed update-autoscaling $INSTANCE_GROUP_NAME --zone=$ZONE --mode=off
  after_https=$(echo $GITLAB_URL| grep -oP '(?<=https://).*')
  gitlab_url="https://${GITLAB_USERNAME}:${GITLAB_TOKEN}@${after_https}"
  array=($(gcloud compute instances list --format="get(name)"))
  echo -e "${CYAN}Instances: ${array[*]} ${STANDARD_COLOR}"
for instances in "${array[@]}"
do
  echo -e "${CYAN}Updating: $instances${STANDARD_COLOR}"
gcloud compute ssh $instances --zone $ZONE --command "sudo systemctl stop phygital && sudo systemctl disable phygital && sudo rm -rf /development && sudo rm -rf /var/www/phygital  && cd / && sudo git clone -b redisServer $gitlab_url && cd /development/UI_MVC/ClientApp && sudo npm i && cd ../ && sudo dotnet publish UI_MVC.csproj -c Release -o /publish && cd /var/www/&& sudo mkdir phygital && sudo cp -r /publish /var/www/phygital/publish && sudo systemctl enable phygital && sudo systemctl start phygital"
done
sleep 120
gcloud compute instance-groups managed update-autoscaling $INSTANCE_GROUP_NAME --zone=$ZONE --mode=on
ntfy send -m "Instances updated" robskigcloud
show_menu
}
function create_backup() {
source ./CONFIG.txt
checks
if(gcloud sql instances list --format="value(name)" | grep -q $DB_NAME); then
  echo -e "${GREEN}Database exists starting backup${STANDARD_COLOR}"
  current_datetime=$(date +"%d-%m-%Y_%H:%M")
  gcloud sql backups create --instance=$DB_NAME --location=$REGION --description="Backup created on $current_datetime"
  echo -e "${GREEN}Backup created${STANDARD_COLOR}"
  else
  echo -e "${RED}Database does not exist${STANDARD_COLOR}"
fi
show_menu    
}
function restore_backup() {
  source ./CONFIG.txt
  checks
  echo -e "${CYAN}list of backups to restore from${STANDARD_COLOR}"
  name=$(gcloud sql backups list --instance=$DB_NAME --format="value(id)")
  time=$(gcloud sql backups list --instance=$DB_NAME --format="value(windowStartTime)")
  
  for (( i = 0; i < ${#name[@]}; i++ ))
   do
      echo -e "$i) ${GREEN}Backup name: ${name[i]} Time: ${time[i]}${STANDARD_COLOR}"
  done
  read -p "Enter your choice of which backup to restore: " number
  gcloud sql backups restore "${name[$number]}" --restore-instance=$DB_NAME
  show_menu
  }
show_menu

