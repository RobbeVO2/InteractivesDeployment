#!/bin/bash
function checkError() {
  # check if the last command was successful or not and increment the countErros variable if it was not successful (for notification)
    if [ $? -ne 0 ]; then
        echo -e "${RED}Error occured${STANDARD_COLOR}"
        countErros=$((countErros+1))
    fi
}

function show_menu() { # Show the menu
    echo -e "${CYAN}---------Menu---------${STANDARD_COLOR}"
    echo -e "${CYAN}------instances-------${STANDARD_COLOR}"
    echo -e "${CYAN}1. Setup infrastructure${STANDARD_COLOR}"
    echo -e "${CYAN}2. Delete infrastructure${STANDARD_COLOR}"
    echo -e "${CYAN}3. Delete infrastructure without db${STANDARD_COLOR}"
    echo -e "${CYAN}4. Update instances${STANDARD_COLOR}"
    echo -e "${CYAN}-------database-------${STANDARD_COLOR}"
    echo -e "${CYAN}5. Create backup${STANDARD_COLOR}"
    echo -e "${CYAN}6. Restore backup${STANDARD_COLOR}"
    echo -e "${CYAN}--------CONFIG--------${STANDARD_COLOR}"
    echo -e "${CYAN}7. Edit config file${STANDARD_COLOR}"
    echo -e "${CYAN}8. Exit${STANDARD_COLOR}"
    read -p "Enter your choice: " choice
    case $choice in
        1) setup_infrastructure;;
        2) delete_infrastructure;;
        3) delete_infrastructure --no-db;;
        4) Update_instances;;
        5) create_backup;;
        6) restore_backup;;
        7) edit_config;;
        8) exit 0;;
        
        *) echo -e "${RED}Invalid choice${STANDARD_COLOR}" && show_menu;;
    esac
}

function edit_config() {
  #edit the config file
  editor=""
  echo -e "${CYAN}-------Editing the config file-------${STANDARD_COLOR}"
  while ( ! which $editor &> /dev/null) do  
  read -p "choose your favorite editor: " editor
  if ( ! which $editor &> /dev/null) then
    echo -e "${RED}editor not found${STANDARD_COLOR}"
  fi
  done
  $editor $filename
  echo -e "${GREEN}config file edited${STANDARD_COLOR}"
  show_menu
}
function checks() {
  
    source $filename # source the config file
    echo -e "${YELLOW}-------running checks-------${STANDARD_COLOR}" 
     if (find gcloud --version >> /dev/null); then 
       # check if gcloud is installed
            echo -e " ${GREEN}gcloud is installed${STANDARD_COLOR}"
        else
            echo  -e  " ${RED}gcloud sdk is not installed please install install it before running this script${STANDARD_COLOR}"
            exit 1
        fi
        # check if the Billing account is set
                if [ -z "$(gcloud beta billing projects describe $PROJECT_ID --format="value(billingAccountName)")" ] ;then 
                  # check if the billing account is set
                    echo -e " ${RED}billing account is not set setting it via config file${STANDARD_COLOR}"
                    gcloud beta billing projects link $PROJECT_ID --billing-account=$BILLING_ACCOUNT
                else
                    echo  -e  " ${GREEN}billing account is set ${STANDARD_COLOR}"
                fi
        
        if (gcloud services list --enabled | grep -q secretmanager)then
                  # check if secretmanager is enabled
                    echo -e " ${GREEN}secretmanager.googleapis.com is enabled${STANDARD_COLOR}"
                else
                    echo -e " ${RED}secretmanager.googleapis.com is not enabled${STANDARD_COLOR}"
                    echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
                    gcloud services enable secretmanager.googleapis.com --quiet
                    echo -e "${GREEN}secretmanager.googleapis.com is enabled${STANDARD_COLOR}"
                fi
                if (gcloud services list --enabled | grep -q cloudresourcemanager)then
                  # check if cloudresourcemanager is enabled
                    echo -e " ${GREEN}cloudresourcemanager.googleapis.com is enabled${STANDARD_COLOR}"
                else
                    echo -e " ${RED}cloudresourcemanager.googleapis.com is not enabled${STANDARD_COLOR}"
                    echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
                    gcloud services enable cloudresourcemanager.googleapis.com --quiet
                    echo -e "${GREEN}cloudresourcemanager.googleapis.com is enabled${STANDARD_COLOR}"
                fi
                if(gcloud services list --enabled | grep -q sqladmin.googleapis.com); then
                  # check if sqladmin is enabled
                    echo -e " ${GREEN}sqladmin.googleapis.com is enabled${STANDARD_COLOR}"
                else
                    echo -e " ${RED}sqladmin.googleapis.com is not enabled${STANDARD_COLOR}"
                    echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
                    gcloud services enable sqladmin.googleapis.com --quiet
                    echo -e "${GREEN}sqladmin.googleapis.com is enabled${STANDARD_COLOR}"
                fi
                
                if(gcloud services list --enabled | grep -q compute.googleapis.com); then
                  # check if compute is enabled
                    echo -e " ${GREEN}compute.googleapis.com is enabled${STANDARD_COLOR}"
                else
                    echo -e " ${RED}compute.googleapis.com is not enabled${STANDARD_COLOR}"
                    echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
                    gcloud services enable compute.googleapis.com --quiet
                    echo -e "${GREEN}compute.googleapis.com is enabled${STANDARD_COLOR}"
                fi
                
                
                if (gcloud services list --enabled | grep -q redis.googleapis.com); then
                  # check if redis is enabled
                    echo -e " ${GREEN}redis.googleapis.com is enabled${STANDARD_COLOR}"
                else
                    echo -e " ${RED}redis.googleapis.com is not enabled${STANDARD_COLOR}"
                    echo -e "${YELLOW}enabeling${STANDARD_COLOR}"
                    gcloud services enable redis.googleapis.com --quiet
                    echo -e "${GREEN}redis.googleapis.com is enabled${STANDARD_COLOR}"
                fi
                
               

      
        
        # check if the ssl static ip for the loadbalancer exists
                if (gcloud compute addresses list --format="value(Name)" | grep -q $LOADBALANCER_STATIC_ADDRESS_NAME ); then
                  echo -e " ${GREEN}loadbalancer static address exists${STANDARD_COLOR}"
                  else 
                  echo -e " ${RED}loadbalancer static address does not exist${STANDARD_COLOR}"
                  read -p "do you want to create a loadbalancer static address? (y/n): " choice
                  if [ $choice == "y" ]; then
                    gcloud compute addresses create $LOADBALANCER_STATIC_ADDRESS_NAME --global
                    echo -e "${GREEN}loadbalancer static address created${STANDARD_COLOR}"
                    echo -e "${YELLOW}now put this $(gcloud compute addresses list --format="value(address)") ip into your dns and wait a couple minutes ${STANDARD_COLOR}"
                    exit 1
                  else
                    echo -e "${RED}create a loadbalancer static address and enter the gcloud name in the config file and rerun the program${STANDARD_COLOR}"
                    exit 1
                  fi
                fi
        
        
        # check if the ssl certificate exists
        if (gcloud compute ssl-certificates list --format="value(Name)" | grep -q $SSL_CERT_NAME ) ;then
          echo -e " ${GREEN}ssl certificate exists${STANDARD_COLOR}"
        else
          echo -e " ${RED}ssl certificate does not exist${STANDARD_COLOR}"
          read -p "do you want to create a ssl certificate? (y/n): " choice
          if [ $choice == "y" ]; then
            gcloud compute ssl-certificates create $SSL_CERT_NAME --domains $DOMAIN_NAME
            echo -e "${GREEN}ssl certificate created${STANDARD_COLOR}"
          else
            echo -e "${RED}create an ssl certificate and enter the gcloud name in the config file and rerun the program${STANDARD_COLOR}"
            exit 1
          fi
        fi
        
        if (gcloud compute ssl-policies list --format="value(name)" | grep -q $SSL_POLICY_NAME); then
          # check if the ssl policy exists
            echo -e " ${GREEN}ssl policy exists${STANDARD_COLOR}"
        else
          echo -e " ${RED}ssl policy does not exist${STANDARD_COLOR}"
          read -p "do you want to create a ssl policy? (y/n): " choice
          if [ $choice == "y" ]; then
            gcloud compute ssl-policies create $SSL_POLICY_NAME --profile=MODERN
            echo -e "${GREEN}ssl policy created${STANDARD_COLOR}"
          else
            echo -e "${RED}create an ssl policy and enter the gcloud name in the config file and rerun the program${STANDARD_COLOR}"
            exit 1
          fi
        fi
        
         echo -e "${YELLOW}-------concluding checks-------${STANDARD_COLOR}" 
        
        echo -e "${YELLOW}-------checking permissions-------${STANDARD_COLOR}"
        
        echo -e "${YELLOW}checking if the compute engine service account has the right permissions${STANDARD_COLOR}"
        SERVICE_ACCOUNT=$(gcloud iam service-accounts list --project="$PROJECT_ID" --quiet | grep "Compute Engine" | cut -d ' ' -f 7) 
        gcloud projects add-iam-policy-binding ${PROJECT_ID} \
                    --member=serviceAccount:$SERVICE_ACCOUNT \
                    --role="roles/secretmanager.admin" --quiet &> /dev/null
      
        
#        gcloud projects get-iam-policy "$(gcloud config list --format="value(core.project)")" --flatten="bindings[].members" --format='table(bindings.role)' | grep -q roles/cloudsql.admin
        # check if the user has the cloudsql.admin role
        gcloud projects add-iam-policy-binding "$( gcloud config list --format="value(core.project)")" \
            --member=user:"$( gcloud config list --format="value(core.account)")" \
            --role=roles/cloudsql.admin \
            --quiet &> /dev/null

        echo -e "${GREEN}-------permissions checked and added-------${STANDARD_COLOR}"
}

function setup_infrastructure() {
    countErros=0
    source $filename # source the config file (for the variables)
    after_https=$(echo $GITLAB_URL| grep -oP '(?<=https://).*')
    gitlab_url="https://${GITLAB_USERNAME}:${GITLAB_TOKEN}@${after_https}"
    #reformat the gitlab url
    
    checks
    echo -e "${CYAN}-----Starting the deployment-----${STANDARD_COLOR}"
    echo -e "${YELLOW}gcloud project configured?${STANDARD_COLOR}"
    if (gcloud config list --format='value(core.project)' >>/dev/null); then
      # check if the gcloud project is configured
        echo -e " ${GREEN}gcloud project is configured${STANDARD_COLOR}"
    else
        echo  -e  " ${RED}gcloud sdk is not configured please configure it before running this script${STANDARD_COLOR}"
        exit 1
    fi
    
    
    echo -e "${CYAN} Creating the database${STANDARD_COLOR}"
    if(gcloud sql instances list --format="value(name)" | grep -q $DB_NAME); then
      #check if db exists
        echo -e "${YELLOW}Database already exists${STANDARD_COLOR}"
    else
        echo -e "${YELLOW}Creating database${STANDARD_COLOR}"
        gcloud sql instances create "$DB_NAME" --database-version="$DB_TYPE" --tier="$DB_ENGINE_TYPE" --region="$REGION" --root-password="$DB_PASS" --authorized-networks="0.0.0.0/0" &> /dev/null # create the database
    fi
    
     #TODO add check for redis
    echo -e "${CYAN}Creating the redis instance${STANDARD_COLOR}"
    if(gcloud redis instances list --region=$REGION --format="value(name)" | grep -q $REDIS_NAME); then
      #check if redis exists
        echo -e "${YELLOW}Redis instance already exists${STANDARD_COLOR}"
    else
        echo -e "${YELLOW}Creating redis instance${STANDARD_COLOR}"
      gcloud redis instances create $REDIS_NAME --tier=basic --size=1 --region=$REGION --redis-version=redis_7_0 --network="$(gcloud compute networks list --uri | grep -oP '(?<=/compute/v1/).+')" --zone=$ZONE --connect-mode=DIRECT_PEERING --display-name=$REDIS_NAME &> /dev/null # create the redis instance
    fi
    
    DB_HOST=\"$(gcloud sql instances describe $DB_NAME --format="value(ipAddresses.ipAddress)" | cut -d ';' -f 1)\" # get the db ip
    REDISCONNECT="$(gcloud redis instances describe $REDIS_NAME --region=$REGION --format="value(host)")":"$(gcloud redis instances describe $REDIS_NAME --region=$REGION --format="value(port)")" # get the redis ip and port
    # check if the instance template exists and delete it if it does
    if(gcloud compute instance-templates list --format="value(name)" | grep -q $TEMPLATE_NAME &> /dev/null)
    then
    gcloud compute instance-templates delete $TEMPLATE_NAME  --quiet &> /dev/null
    fi
    # bucket creation
    # create service account
    gcloud iam service-accounts create $SERVICE_ACCOUNT_BUCKET_NAME \
    --display-name="${SERVICE_ACCOUNT_BUCKET_NAME}" &> /dev/null # create the service account for the bucket
    gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
    --role="roles/storage.admin"  &> /dev/null # add the storage admin role to the service account
    
    gcloud storage buckets create gs://${BUCKET_NAME} --no-public-access-prevention --location="$REGION" &> /dev/null # create the bucket
        gcloud storage buckets add-iam-policy-binding gs://${BUCKET_NAME} --member=allUsers --role=roles/storage.objectViewer --quiet  &> /dev/null # add the object viewer role to the bucket so all users can view the bucket
            gcloud storage buckets update --clear-soft-delete gs://${BUCKET_NAME} --quiet &> /dev/null # update the bucket to clear the soft delete

    gcloud iam service-accounts keys create ./KEY.JSON \
        --iam-account="${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
        --quiet &> /dev/null # get key file for the service account to use for the bucket
        #end bucket creation
        
        #start key creation
    gcloud secrets delete service-account-key --quiet &> /dev/null # delete the service account key if it exists
    gcloud secrets delete env_vars --quiet &> /dev/null # delete the env_vars secret if it exists
    gcloud secrets create service-account-key --data-file=./KEY.JSON --quiet &> /dev/null # create the service account key secret
    rm ./KEY.JSON # remove the key file
    
    # create the env_vars secret
    echo "DB_HOST=$DB_HOST" > /tmp/env_vars.txt
    echo "GITLAB_BRANCH=$GITLAB_BRANCH" >> /tmp/env_vars.txt
    echo "DB_USER=$DB_USER" >> /tmp/env_vars.txt
    echo "DB_PASS=$DB_PASS" >> /tmp/env_vars.txt
    echo "DB_DB=$DB_DB" >> /tmp/env_vars.txt
    echo "bucket_name=$BUCKET_NAME" >> /tmp/env_vars.txt
    echo "project_id=$PROJECT_ID" >> /tmp/env_vars.txt
    echo "REDISCONNECT=$REDISCONNECT" >> /tmp/env_vars.txt
    echo "gitlab_url=$gitlab_url" >> /tmp/env_vars.txt
    echo "API_KEY_CHECKER=$API_KEY_CHECKER" >> /tmp/env_vars.txt
    gcloud secrets create env_vars --data-file=/tmp/env_vars.txt &> /dev/null
    rm /tmp/env_vars.txt
    #end key creation
    
    
    # create the instance template
    echo -e "${CYAN}Creating the instance template${STANDARD_COLOR}"
    gcloud compute instance-templates create $TEMPLATE_NAME \
          --image-project=debian-cloud \
          --image-family=debian-12 \
          --machine-type=$MACHINE_TYPE \
          --scopes="https://www.googleapis.com/auth/cloud-platform" \
          --metadata-from-file="startup-script=./StartEngine.sh" &> /dev/null
   
   # create the instance group   
     echo -e "${CYAN}Creating the instance group${STANDARD_COLOR}"                         
    gcloud compute instance-groups managed create $INSTANCE_GROUP_NAME --zone=$ZONE --template=$TEMPLATE_NAME --size=$START_AMOUNT_ENGINES &> /dev/null

    checkError
    
    # create the firewall rule
    echo -e "${CYAN}Creating the firewall rule${STANDARD_COLOR}"
    gcloud compute firewall-rules create allowhttps --action=ALLOW --rules=tcp:443,tcp:80,tcp:5000 --source-ranges=0.0.0.0/0 &> /dev/null
    checkError
    
    #set autoscaling of the instance group
    echo -e "${CYAN}Setting the autoscaling${STANDARD_COLOR}"
    gcloud compute instance-groups managed set-autoscaling $INSTANCE_GROUP_NAME \
      --zone=$ZONE \
      --max-num-replicas $MAX_AMOUNT_ENGINES \
      --target-cpu-utilization 0.80 \
      --cool-down-period 450 &> /dev/null
    checkError
    
    #create healthcheck
    echo -e "${CYAN}Creating the healthcheck${STANDARD_COLOR}"
    gcloud compute http-health-checks create lb-health --check-interval 5s --unhealthy-threshold 2  --request-path /health --port 5000 &> /dev/null
    checkError
    
    #set the port mapping
    echo -e "${CYAN}Setting the port mapping${STANDARD_COLOR}"
    gcloud compute instance-groups set-named-ports $INSTANCE_GROUP_NAME --named-ports=http:5000 --zone=$ZONE &> /dev/null
    checkError
   
   #creat the load balancer backend 
    echo -e "${CYAN}Creating the load balancer backend${STANDARD_COLOR}"
    gcloud compute backend-services create lb-backend --http-health-checks lb-health --port-name=http --protocol HTTP  --session-affinity=GENERATED_COOKIE --global &> /dev/null
    checkError
    
    #add the instance group to the backend
    echo -e "${CYAN}Adding the instance group to the backend${STANDARD_COLOR}"
    gcloud compute backend-services add-backend lb-backend --instance-group $INSTANCE_GROUP_NAME --global --instance-group-zone=$ZONE  --quiet &> /dev/null 
    checkError
    
    #create the ssl policy (only do this once)
#    gcloud compute ssl-certificates create my-ssl-cert --domains "www.interactives.site" --global 
    echo -e "${CYAN}Creating the load balancer map${STANDARD_COLOR}"
    gcloud compute url-maps create lb-map --default-service lb-backend &> /dev/null
    checkError
    
    #create the load balancer proxy
    echo -e "${CYAN}Creating the load balancer proxy${STANDARD_COLOR}"
    gcloud compute target-https-proxies create lb-proxy --url-map lb-map \
    --ssl-certificates $SSL_CERT_NAME --ssl-policy=$SSL_POLICY_NAME &> /dev/null
    checkError
    
    #create the load balancer frontend
    echo -e "${CYAN}Creating the load balancer frontend${STANDARD_COLOR}"
    gcloud compute forwarding-rules create lb-frontend --global --target-https-proxy lb-proxy --ports=443 --address $LOADBALANCER_STATIC_ADDRESS_NAME &> /dev/null
    checkError
    
    #print the ip address of the load balancer
    gcloud compute forwarding-rules describe lb-frontend --global --format 'value(IPAddress)'
    
    #send a notification if ntfy is installed (niet belangrijk)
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
  gcloud secrets delete env_vars --quiet &> /dev/null # delete the env_vars secret
  gcloud secrets delete service-account-key --quiet &> /dev/null # delete the service account key
  
  source $filename # source the config file
  
    echo -e "${CYAN}-----Deleting the deployment-----${STANDARD_COLOR}"
    
    if [[ $* == *--no-db* ]]
    then
      #check if the user wants to delete the database or not for a quicker restart
        echo -e "${YELLOW}Skipping the database deletion${STANDARD_COLOR}"
    else
    echo -e "${YELLOW}Deleting the Redis${STANDARD_COLOR}"
    gcloud redis instances delete $REDIS_NAME --region=$REGION --quiet &> /dev/null # delete the redis instance
    echo -e "${YELLOW}Deleting the Database${STANDARD_COLOR}"
    gcloud sql instances delete $DB_NAME  --quiet &> /dev/null # delete the database
    checkError
    fi
    
    
    #delete the bucket
    gcloud storage rm -r gs://${BUCKET_NAME} --quiet &> /dev/null
    
    #delete the service account
    gcloud iam service-accounts delete "${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" --quiet &> /dev/null 
    
    #delete the load balancer frontend
    echo -e "${YELLOW}Deleting lb frontend${STANDARD_COLOR}" 
    gcloud compute forwarding-rules delete lb-frontend --global --quiet &> /dev/null
    checkError
    
    #delete the load balancer proxy
    echo -e "${YELLOW}Deleting lb proxy${STANDARD_COLOR}"
    gcloud compute target-https-proxies delete lb-proxy --quiet &> /dev/null
    checkError
    
    #delete the load balancer map
    echo -e "${YELLOW}Deleting lb map ${STANDARD_COLOR}"
    gcloud compute url-maps delete lb-map  --quiet &> /dev/null
    checkError
    
    #delete the load balancer backend
    echo -e "${YELLOW}Deleting lb backend ${STANDARD_COLOR}"
    gcloud compute backend-services delete lb-backend --global --quiet &> /dev/null
    checkError
    
    #delete the healthcheck
    echo -e "${YELLOW}Deleting healthcheck ${STANDARD_COLOR}"
    gcloud compute http-health-checks delete lb-health  --quiet &> /dev/null
    checkError
    
    #delete the instance group
    echo -e "${YELLOW}Deleting instance-group ${STANDARD_COLOR}"
    gcloud compute instance-groups managed delete $INSTANCE_GROUP_NAME --zone=$ZONE --quiet &> /dev/null
    checkError
    
    #delete the instance template
    echo -e "${YELLOW}Deleting instance template ${STANDARD_COLOR}"
    gcloud compute instance-templates delete $TEMPLATE_NAME --quiet &> /dev/null
    checkError
    
    #delete the firewall rule
    echo -e "${YELLOW}Deleting firewall rules ${STANDARD_COLOR}"
    gcloud compute firewall-rules delete allowhttps --quiet &> /dev/null
    checkError
    
    echo -e "${YELLOW}Deleting the ssl certificate ${STANDARD_COLOR}"
    gcloud projects remove-iam-policy-binding $PROJECT_ID \
        --member="serviceAccount:${SERVICE_ACCOUNT_BUCKET_NAME}@${PROJECT_ID}.iam.gserviceaccount.com" \
        --role="roles/storage.admin" &> /dev/null
    checkError
    
    echo -e "$GREEN succesfully deleted $STANDARD_COLOR"
    
    #send a notification if ntfy is installed (niet belangrijk)
    if ( which ntfy  &> /dev/null)
    then
    echo "sending notification"
    ntfy send -m "Infrastructure deletion completed with $countErros errors" robskigcloud > /dev/null
    fi
    countErros=0
    show_menu
}

function Update_instances() {
  #update the instances
  source $filename # source the config fileµ
  checks
  
  #stop the autoscaling
  gcloud compute instance-groups managed update-autoscaling $INSTANCE_GROUP_NAME --zone=$ZONE --mode=off
    
  #reformat the gitlab url
  after_https=$(echo $GITLAB_URL| grep -oP '(?<=https://).*')
  gitlab_url="https://${GITLAB_USERNAME}:${GITLAB_TOKEN}@${after_https}"

  #get the instances
  array=($(gcloud compute instances list --format="get(name)"))
  echo -e "${CYAN}Instances: ${array[*]} ${STANDARD_COLOR}"
  #update the instances
for instances in "${array[@]}"
do
  echo -e "${CYAN}Updating: $instances${STANDARD_COLOR}"
#update the current instance
gcloud compute ssh $instances --zone $ZONE --command "sudo systemctl stop phygital && sudo systemctl disable phygital && sudo rm -rf /development && sudo rm -rf /var/www/phygital  && cd / && sudo git clone -b $GITLAB_BRANCH $gitlab_url && cd /development/UI_MVC/ClientApp && sudo npm i && cd ../ && sudo dotnet publish UI_MVC.csproj -c Release -o /publish && cd /var/www/&& sudo mkdir phygital && sudo cp -r /publish /var/www/phygital/publish && sudo systemctl enable phygital && sudo systemctl start phygital"
done
# wait to start the autoscaling
sleep 120

#start the autoscaling
gcloud compute instance-groups managed update-autoscaling $INSTANCE_GROUP_NAME --zone=$ZONE --mode=on
#send a notification if ntfy is installed (niet belangrijk)
ntfy send -m "Instances updated" robskigcloud
show_menu
}

function create_backup() {
  #create a backup of the database
source $filename # source the config file
checks
echo -e "${CYAN}Checking if the database exists${STANDARD_COLOR}"
#check if the database exists
if(gcloud sql instances list --format="value(name)" | grep -q $DB_NAME); then
  echo -e "${GREEN}Database exists starting backup${STANDARD_COLOR}"
  
  #get current date and time
  current_datetime=$(date +"%d-%m-%Y_%H:%M")
  
  #create the backup
  gcloud sql backups create --instance=$DB_NAME --location=$REGION --description="Backup created on $current_datetime"
  if($? -eq 0); then
  echo -e "${GREEN}Backup created${STANDARD_COLOR}"
  else
  echo -e "${RED}Error creating backup${STANDARD_COLOR}"
  fi
  else
  echo -e "${RED}Database does not exist${STANDARD_COLOR}"
fi
show_menu    
}

function restore_backup() {
  source ./CONFIG.txt # source the config file
  
  checks
  
  echo -e "${CYAN}list of backups to restore from${STANDARD_COLOR}"
  
  name=$(gcloud sql backups list --instance=$DB_NAME --format="value(id)")
  time=$(gcloud sql backups list --instance=$DB_NAME --format="value(windowStartTime)")
  #display the backups
  for (( i = 0; i < ${#name[@]}; i++ ))
   do
      echo -e "$i) ${GREEN}Backup name: ${name[i]} Time: ${time[i]}${STANDARD_COLOR}"
  done
 while ($number -lt 0 || $number -ge ${#name[@]})do
  read -p "Enter your choice of which backup to restore: " number
  gcloud sql backups restore "${name[$number]}" --restore-instance=$DB_NAME
  if($number -ge ${#name[@]}); then
  echo -e "${RED}Invalid choice${STANDARD_COLOR}"
  fi
  done
  show_menu
  }
  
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
choice=""
while [ ! "$choice" = "Y" ] && [ ! "$choice" = "n" ] && [ ! "$choice" = "y" ] && [ ! "$choice" = "N" ] ; do
read -p "do you want to choose a config file (default is ./CONFIG.txt)? (y/N): " choice
if [ "$choice" = "" ] ; then
  choice="n"
fi
done
if [ "$choice" = "Y" ] || [ "$choice" = "y" ]; then
  while [ ! -f "$filename" ]; do
    read -p "Enter the name of the config file: " filename
    if [ ! -f "$filename" ]; then
      echo -e "${RED}File not found${STANDARD_COLOR}"
    fi
  done
else
  filename="./CONFIG.txt"
  
fi

if (find $filename &> /dev/null); then
    echo -e "${GREEN}$filename found${STANDARD_COLOR}"
    
    
else
    echo -e "${RED}$filename not found${STANDARD_COLOR}"
    choice=0 
    while ( [ $choice -ne 1 ] && [ $choice -ne 2 ] ) do
    echo -e "${YELLOW} do you want to use your own file name press 1 or do you want to create a config file press 2 ${STANDARD_COLOR}"
    read -p "Enter your choice: " choice
    if [ "$choice" -eq 1 ]; then
    read -p "Enter the name of the custom config file: " filename
    echo -e "${GREEN}Using $filename${STANDARD_COLOR}"
    elif [ "$choice" -eq 2 ]; then
      cp ./CONFIGTemplate.txt ./CONFIG.txt
      filename="./CONFIG.txt"
      echo -e "${GREEN}CONFIG.txt created${STANDARD_COLOR}"
    else
      echo -e "${RED}Invalid choice${STANDARD_COLOR}"
    fi
done
    
    
fi

  
show_menu

