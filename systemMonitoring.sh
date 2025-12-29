#!/bin/bash

# this is real time production script for service and resource monitoring.
#set -x
set -eou pipefail

log_dir="/var/log/monitoring"
log_file="$log_dir/monitor_"$(date +'%Y%m%d')".log"
script_name="$0"
critical_services=("nginix" "mysql" "redis")
alert_email="abc@gmail.com"




initialize(){
	>"$log_file"
	if [[ $EUID -ne 0 ]]; then
		echo "Script must be run as root user"
		exit 1
	fi
	[[ ! -d "$log_dir" ]] && mkdir -p "$log_dir"
	log_info "====starting script $script_name"
}

log_info(){
	local message="$(date +'%Y%m%d-%H:%M:%S') [INFO] $*"
	echo "$message" |tee -a "$log_file"
}
log_warming(){
	local message="$(date +'%Y%m%d-%H:%M:%S') [WARN] $*"
	echo "$message" |tee -a "$log_file"
}
log_error(){
	local message="$(date +'%Y%m%d-%H:%M:%S') [ERROR] $*"
        echo "$message" |tee -a "$log_file"
}
check_services(){
	log_info "checking system services...."
	local failed_services=()	
	for i in "${critical_services[@]}"; do
		if systemctl is-active --quiet "$i"; then
			log_info "$i is running"
		else
			log_error "$i is not running"
			log_info "Attempting to start the service $i"
			if systemctl restart "$i"; then
				sleep 2
				if systemctl is-active --quiet "$i"; then
					log_info "$i service start successfully."
				else
					failed_services+=("$i")
					log_error "Unable to start the $i service."
				fi
			else
				log_error "Unable to find the service $i"
			fi
		fi
	done

	if [[ ${#failed_services[@]} -gt 0 ]]; then
		return 1
	else
		return 0
	fi
}
disk_usage(){
	log_info "Checking disk space..."
	local usage=$(df -h|awk 'NR==3 {print $5}'|sed 's/%//')
	if [ "$usage" -ge 80 ]; then
		log_warning "Disk usage is out of threshold limit , used ${usage}%"
		return 1
	else
		log_info "Disk usage is under threshold limit , used ${usage}%"
		return 0
	fi
}
memory_usage(){
	log_info "Checking memory usage..."
	local usage=$(free -h|awk 'NR==2{print $3}'|sed 's/Gi//')
	usage1=${usage%.*}
	if [ "$usage1" -ge 3 ]; then 
		log_warning "Mem usage is out of threshold limit , used ${usage1}Gi"
		return 1
        else
                log_info "Mem usage is under threshold limit , used ${usage1}Gi"
		return 0
        fi
}
health_check(){
	local status=0
	check_services || status=1
	disk_usage || status=1
	memory_usage || status=1

	if [[ "$status" -eq 0 ]]; then
		log_info "All check passed..."
	else
		log_error "Some check failed.."
	fi
	#return status
}

initialize 
health_check 
