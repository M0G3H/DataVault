#!/bin/bash

#===============================================================================
# Professional Backup Solution v2.0
# A comprehensive backup script with compression, encryption, logging,
# incremental backup, and notifications - suitable for enterprise environments.
#===============================================================================
# Author: [M0G3H]
# License: MIT
  VERSION="2.6"
#===============================================================================

set -euo pipefail
IFS=$'\n\t'

# =============================================================================
# Configuration
# =============================================================================
readonly SCRIPT_NAME=$(basename "$0")
readonly SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
readonly HOSTNAME=$(hostname)

# Backup Configuration
BACKUP_NAME="backup_${HOSTNAME}_${TIMESTAMP}"
BACKUP_SOURCES=(
    "/home/user/haproxy"
)
BACKUP_DEST="/backup/storage"
EXCLUDE_PATTERNS=(
    "*.tmp"
    "*.log"
    "node_modules"
    ".git"
    "__pycache__"
    "*.pyc"
)

# Compression Settings
COMPRESSION_TYPE="zstd"  # Options: gzip, bzip2, xz, zstd
COMPRESSION_LEVEL=3      # zstd: 1-19, gzip: 1-9

# Encryption Settings
ENCRYPTION_ENABLED=true
ENCRYPTION_ALGORITHM="AES256"
ENCRYPTION_KEY_FILE="/etc/backup/backup.key"
ENCRYPTION_PASS_FILE="/etc/backup/backup.pass"

# Retention Policy
RETENTION_DAILY=7
RETENTION_WEEKLY=4
RETENTION_MONTHLY=3

# Notification Settings
NOTIFICATION_ENABLED=false
NOTIFICATION_METHOD="email"  # Options: email, slack, webhook
EMAIL_FROM="backup@company.com"
EMAIL_TO="admin@company.com"
EMAIL_SUBJECT="Backup Report - $(date +"%Y-%m-%d")"
SMTP_SERVER="smtp.company.com"
SMTP_PORT=587

# Slack Notification (optional)
SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"

# Logging
readonly LOG_DIR="/var/log/backup"
readonly LOG_FILE="${LOG_DIR}/backup_$(date +"%Y-%m-%d").log"
readonly LOG_LEVEL="INFO"  # DEBUG, INFO, WARN, ERROR
mkdir -p "$LOG_DIR" 2>/dev/null
mkdir -p "$BACKUP_DEST" 2>/dev/null

# Performance
readonly MAX_PARALLEL_JOBS=$(nproc)
readonly NICE_LEVEL=10  # CPU priority (higher = lower priority)
readonly IONICE_LEVEL=3 # I/O priority (0-7, higher = lower priority)

# =============================================================================
# Utility Functions
# =============================================================================

# Enhanced logging with colors and log levels
log() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date +"%Y-%m-%d %H:%M:%S.%3N")
    local log_entry="[$timestamp] [$level] $message"
    
    # Console output with colors
    case "$level" in
        DEBUG)  echo -e "\e[90m$log_entry\e[0m" ;;
        INFO)   echo -e "\e[32m$log_entry\e[0m" ;;
        WARN)   echo -e "\e[33m$log_entry\e[0m" >&2 ;;
        ERROR)  echo -e "\e[31m$log_entry\e[0m" >&2 ;;
    esac
    
    # File logging
    echo "$log_entry" >> "$LOG_FILE"
}

# Validate prerequisites
validate_prerequisites() {
    local required_commands=("tar" "gpg" "curl" "rsync")
    local missing_commands=()
    
    for cmd in "${required_commands[@]}"; do
        if ! command -v "$cmd" &>/dev/null; then
            missing_commands+=("$cmd")
        fi
    done
    
    # Check for compression tool
    if ! command -v "$COMPRESSION_TYPE" &>/dev/null; then
        log WARN "$COMPRESSION_TYPE not found, falling back to gzip"
        COMPRESSION_TYPE="gzip"
    fi
    
    if [ ${#missing_commands[@]} -ne 0 ]; then
        log ERROR "Missing required commands: ${missing_commands[*]}"
        return 1
    fi
}

# Check disk space before backup
check_disk_space() {
    local source_size=0
    
    for source in "${BACKUP_SOURCES[@]}"; do
        if [ -d "$source" ]; then
            source_size=$((source_size + $(du -sb "$source" 2>/dev/null | cut -f1)))
        fi
    done
    
    local dest_available
    dest_available=$(df -B1 "$BACKUP_DEST" | awk 'NR==2 {print $4}')
    
    # Need at least 1.5x source size
    local required_space=$((source_size * 3 / 2))
    
    if [ "$dest_available" -lt "$required_space" ]; then
        log ERROR "Insufficient disk space. Required: $(numfmt --to=iec $required_space), Available: $(numfmt --to=iec $dest_available)"
        return 1
    fi
    
    log INFO "Disk space check passed. Available: $(numfmt --to=iec $dest_available)"
}

# Create exclude parameters for tar
create_exclude_params() {
    local exclude_params=""
    for pattern in "${EXCLUDE_PATTERNS[@]}"; do
        exclude_params="$exclude_params --exclude=$pattern"
    done
    echo "$exclude_params"
}

# Get compression options based on type
get_compression_options() {
    case "$COMPRESSION_TYPE" in
        zstd)
            echo "--zstd"
            ;;
        gzip)
            echo "--gzip -$COMPRESSION_LEVEL"
            ;;
        bzip2)
            echo "--bzip2"
            ;;
        xz)
            echo "--xz"
            ;;
        *)
            echo "--gzip"
            ;;
    esac
}

# =============================================================================
# Core Backup Functions
# =============================================================================

# Create backup
create_backup() {
    log INFO "Starting backup creation: $BACKUP_NAME"
    
    local temp_dir="${BACKUP_DEST}/temp_${TIMESTAMP}"
    mkdir -p "$temp_dir"
    
    # Verify temp_dir was created
    if [ ! -d "$temp_dir" ]; then
        log ERROR "Failed to create temp directory: $temp_dir"
        return 1
    fi
    
    # Create metadata file
    cat > "${temp_dir}/backup_info.json" << EOF
{
    "backup_name": "$BACKUP_NAME",
    "timestamp": "$(date -Iseconds)",
    "hostname": "$HOSTNAME",
    "user": "$(whoami)",
    "compression": "$COMPRESSION_TYPE",
    "encryption": $ENCRYPTION_ENABLED,
    "sources": [$(printf '"%s",' "${BACKUP_SOURCES[@]}" | sed 's/,$//')]
}
EOF
    
    # Build exclude arguments as array
    local exclude_args=()
    for pattern in "${EXCLUDE_PATTERNS[@]}"; do
        exclude_args+=("--exclude=$pattern")
    done
    
    # Create compressed archive directly
    local archive_file="${temp_dir}/${BACKUP_NAME}.tar.${COMPRESSION_TYPE}"
    
    log INFO "Creating compressed archive with $COMPRESSION_TYPE..."
    log INFO "Source directories: ${BACKUP_SOURCES[*]}"
    
    # Run tar with compression - different approach based on compression type
    local tar_success=false
    
    case "$COMPRESSION_TYPE" in
        zstd)
            if tar -cf "$archive_file" --zstd \
                "${exclude_args[@]}" \
                --warning=no-file-changed \
                "${BACKUP_SOURCES[@]}" 2>> "$LOG_FILE"; then
                tar_success=true
            fi
            ;;
        gzip)
            if tar -czf "$archive_file" \
                "${exclude_args[@]}" \
                --warning=no-file-changed \
                "${BACKUP_SOURCES[@]}" 2>> "$LOG_FILE"; then
                tar_success=true
            fi
            ;;
        bzip2)
            if tar -cjf "$archive_file" \
                "${exclude_args[@]}" \
                --warning=no-file-changed \
                "${BACKUP_SOURCES[@]}" 2>> "$LOG_FILE"; then
                tar_success=true
            fi
            ;;
        xz)
            if tar -cJf "$archive_file" \
                "${exclude_args[@]}" \
                --warning=no-file-changed \
                "${BACKUP_SOURCES[@]}" 2>> "$LOG_FILE"; then
                tar_success=true
            fi
            ;;
        *)
            if tar -czf "$archive_file" \
                "${exclude_args[@]}" \
                --warning=no-file-changed \
                "${BACKUP_SOURCES[@]}" 2>> "$LOG_FILE"; then
                tar_success=true
            fi
            ;;
    esac
    
    if [ "$tar_success" = true ]; then
        local archive_size=$(du -h "$archive_file" | cut -f1)
        log INFO "Archive created successfully (size: $archive_size)"
    else
        log ERROR "Failed to create archive"
        log ERROR "Tar exit code: $?"
        return 1
    fi
    
    local final_file="$archive_file"
    
    # Encrypt if enabled
    if [ "$ENCRYPTION_ENABLED" = true ]; then
        log INFO "Encrypting backup..."
        local encrypted_file="${archive_file}.gpg"
        
        if [ ! -s "$archive_file" ]; then
            log ERROR "Archive file is empty or missing: $archive_file"
            return 1
        fi
        
        if gpg --batch --yes --passphrase-file "$ENCRYPTION_PASS_FILE" \
            --symmetric --cipher-algo "$ENCRYPTION_ALGORITHM" \
            --output "$encrypted_file" "$archive_file" 2>> "$LOG_FILE"; then
            
            if [ -s "$encrypted_file" ]; then
                rm -f "$archive_file"
                final_file="$encrypted_file"
                log INFO "Encryption completed successfully"
                log INFO "Encrypted size: $(du -h "$encrypted_file" | cut -f1)"
            else
                log ERROR "Encryption produced empty file"
                return 1
            fi
        else
            log ERROR "Encryption failed"
            return 1
        fi
    fi
    
    # Move to final destination
    local final_dest="${BACKUP_DEST}/${BACKUP_NAME}"
    mv "$temp_dir" "$final_dest"
    
    # Create checksums (using the new location)
    if command -v sha256sum >/dev/null 2>&1; then
        log INFO "Generating checksum..."
        
        # Find the backup file in the final destination
        cd "$final_dest"
        local backup_file=$(ls -1 | grep -E "\.(gpg|tar\..+)$" | head -1)
        
        if [ -n "$backup_file" ] && [ -f "$backup_file" ]; then
            sha256sum "$backup_file" > checksum.sha256 2>> "$LOG_FILE"
            if [ -f checksum.sha256 ]; then
                log INFO "Checksum created successfully"
                log INFO "Checksum: $(cat checksum.sha256)"
                # Update final_file variable for statistics
                final_file="${final_dest}/${backup_file}"
            else
                log WARN "Checksum file was not created"
            fi
        else
            log WARN "Backup file not found in $final_dest"
        fi
        cd - >/dev/null
    else
        log WARN "sha256sum command not found, skipping checksum"
    fi
    
    # Calculate backup statistics
    if [ -f "$final_file" ]; then
        local backup_size=$(du -h "$final_file" 2>/dev/null | cut -f1)
        log INFO "Backup completed successfully"
        log INFO "Final backup size: $backup_size"
    fi
    
    echo "$final_dest"
}
# Clean up old backups
cleanup_old_backups() {
    log INFO "Starting retention cleanup..."
    
    local cleanup_count=0
    
# Remove daily backups older than retention period
while IFS= read -r -d '' backup_dir; do
    rm -rf "$backup_dir"
    log INFO "Removed old daily backup: $backup_dir"
    ((cleanup_count++))
done < <(find "$BACKUP_DEST" -maxdepth 1 -name "backup_*" -type d \
    -mtime +${RETENTION_DAILY} \
    ! -name "*_Monday*" \
    -print0)

# Remove weekly backups older than retention period
while IFS= read -r -d '' backup_dir; do
    rm -rf "$backup_dir"
    log INFO "Removed old weekly backup: $backup_dir"
    ((cleanup_count++))
done < <(find "$BACKUP_DEST" -maxdepth 1 -name "backup_*_Monday*" -type d \
    -mtime +$((RETENTION_WEEKLY * 7)) \
    ! -name "*_01_*" \
    -print0)

# Remove monthly backups older than retention period
while IFS= read -r -d '' backup_dir; do
    rm -rf "$backup_dir"
    log INFO "Removed old monthly backup: $backup_dir"
    ((cleanup_count++))
done < <(find "$BACKUP_DEST" -maxdepth 1 -name "backup_*_01_*" -type d \
    -mtime +$((RETENTION_MONTHLY * 30)) \
    -print0)
    
    log INFO "Cleanup completed. Removed $cleanup_count old backups"
}

# =============================================================================
# Notification Functions
# =============================================================================

# Send email notification
send_email_notification() {
    local status="$1"
    local message="$2"
    local backup_size="${3:-N/A}"
    local duration="${4:-N/A}"
    
    local email_body
    email_body=$(cat << EOF
Backup Report
========================================
Date: $(date)
Hostname: $HOSTNAME
Status: $status
Backup Size: $backup_size
Duration: $duration

Details:
$message

Backup Log Location: $LOG_FILE
========================================
This is an automated message from backup system.
EOF
)
    
    if command -v mail &>/dev/null; then
        echo "$email_body" | mail -s "$EMAIL_SUBJECT - $status" \
            -S smtp="$SMTP_SERVER:$SMTP_PORT" \
            -S smtp-use-starttls \
            -r "$EMAIL_FROM" \
            "$EMAIL_TO" 2>> "$LOG_FILE"
        
        log INFO "Email notification sent to $EMAIL_TO"
    fi
}

# Send Slack notification (optional)
send_slack_notification() {
    local status="$1"
    local message="$2"
    
    if [ -n "$SLACK_WEBHOOK_URL" ] && [ "$SLACK_WEBHOOK_URL" != "https://hooks.slack.com/services/YOUR/WEBHOOK/URL" ]; then
        local color
        case "$status" in
            SUCCESS) color="good" ;;
            WARNING) color="warning" ;;
            ERROR)   color="danger" ;;
            *)       color="#808080" ;;
        esac
        
        curl -s -X POST -H 'Content-type: application/json' \
            --data "{
                \"attachments\": [{
                    \"color\": \"$color\",
                    \"title\": \"Backup Report - $HOSTNAME\",
                    \"text\": \"$message\",
                    \"fields\": [
                        {
                            \"title\": \"Status\",
                            \"value\": \"$status\",
                            \"short\": true
                        },
                        {
                            \"title\": \"Timestamp\",
                            \"value\": \"$(date)\",
                            \"short\": true
                        }
                    ]
                }]
            }" \
            "$SLACK_WEBHOOK_URL" &>/dev/null
        
        log INFO "Slack notification sent"
    fi
}

# =============================================================================
# Monitoring and Metrics
# =============================================================================

# Collect system metrics
collect_metrics() {
    local metrics_file="${LOG_DIR}/metrics_$(date +"%Y-%m-%d").json"
    
    cat > "$metrics_file" << EOF
{
    "timestamp": "$(date -Iseconds)",
    "backup_name": "$BACKUP_NAME",
    "system": {
        "cpu_usage": $(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1),
        "memory_usage": $(free | grep Mem | awk '{print $3/$2 * 100.0}'),
        "disk_usage": $(df -h "$BACKUP_DEST" | awk 'NR==2 {print $5}' | sed 's/%//'),
        "load_average": "$(uptime | awk -F'load average:' '{print $2}' | xargs)"
    },
    "backup": {
        "size": "$(du -sh "${BACKUP_DEST}/${BACKUP_NAME}" 2>/dev/null | cut -f1)",
        "compression_ratio": "$(calculate_compression_ratio)",
        "encryption": $ENCRYPTION_ENABLED
    }
}
EOF
}

# Calculate compression ratio
calculate_compression_ratio() {
    local total_original=0
    local total_compressed=0
    
    for source in "${BACKUP_SOURCES[@]}"; do
        if [ -d "$source" ]; then
            total_original=$((total_original + $(du -sb "$source" 2>/dev/null | cut -f1)))
        fi
    done
    
    local backup_path="${BACKUP_DEST}/${BACKUP_NAME}"
    if [ -d "$backup_path" ]; then
        total_compressed=$(du -sb "$backup_path" 2>/dev/null | cut -f1)
        
        if [ "$total_original" -gt 0 ] && [ "$total_compressed" -gt 0 ]; then
            echo "scale=2; ($total_original - $total_compressed) / $total_original * 100" | bc
        else
            echo "0"
        fi
    else
        echo "0"
    fi
}

# =============================================================================
# Error Handling and Recovery
# =============================================================================

# Cleanup function
cleanup() {
    local exit_code=$?
    
    log INFO "Cleanup started..."
    
    # Remove temporary files
    if [ -d "${BACKUP_DEST}/temp_*" ]; then
        rm -rf "${BACKUP_DEST}/temp_"*
        log INFO "Temporary files removed"
    fi
    
    # Log final status
    if [ $exit_code -eq 0 ]; then
        log INFO "Backup completed successfully"
    else
        log ERROR "Backup failed with exit code: $exit_code"
    fi
    
    return $exit_code
}


# =============================================================================
# Main Function
# =============================================================================

main() {
    local start_time
    start_time=$(date +%s)
    # Trap signals for graceful cleanup
    trap cleanup EXIT
    trap 'log ERROR "Backup interrupted by user"; exit 130' INT TERM
    
    log INFO "========================================="
    log INFO "Backup Script Started"
    log INFO "Version: $VERSION"
    log INFO "Timestamp: $(date)"
    log INFO "========================================="
    
    # Validate environment
    if ! validate_prerequisites; then
        send_email_notification "ERROR" "Prerequisites check failed"
        exit 1
    fi
    
    # Check if running as root (if needed)
    if [ "$EUID" -ne 0 ]; then
        log WARN "Not running as root. Some backups may fail due to permissions"
    fi
    
    # Check disk space
    if ! check_disk_space; then
        send_email_notification "ERROR" "Disk space check failed"
        exit 1
    fi
    
    # Perform backup
    if create_backup; then
        local end_time
        end_time=$(date +%s)
        local duration=$((end_time - start_time))
        local backup_size
        backup_size=$(du -sh "${BACKUP_DEST}/${BACKUP_NAME}" | cut -f1)
        
        # Cleanup old backups
        cleanup_old_backups
        
        # Collect metrics
        collect_metrics
        
        # Send success notification
        local success_message="Backup completed successfully in ${duration} seconds. Size: ${backup_size}"
        send_email_notification "SUCCESS" "$success_message" "$backup_size" "${duration}s"
        send_slack_notification "SUCCESS" "$success_message"
        
        log INFO "========================================="
        log INFO "Backup completed in ${duration} seconds"
        log INFO "========================================="
        exit 0
    else
        local end_time
        end_time=$(date +%s)
        local duration=$((end_time - start_time))
        
        local error_message="Backup failed after ${duration} seconds"
        send_email_notification "ERROR" "$error_message"
        send_slack_notification "ERROR" "$error_message"
        
        log ERROR "========================================="
        log ERROR "Backup failed after ${duration} seconds"
        log ERROR "========================================="
        exit 1
    fi
}

# =============================================================================
# Script Execution
# =============================================================================

# Display usage
usage() {
    cat << EOF
Usage: $SCRIPT_NAME [OPTIONS]

Professional Backup Solution $VERSION

Options:
    -h, --help          Show this help message
    -v, --version       Show version information
    -d, --dry-run       Perform a dry run without actual backup
    -c, --config FILE   Use custom configuration file
    -l, --list          List all available backups
    --verify BACKUP     Verify the integrity of a specific backup

Examples:
    $SCRIPT_NAME
    $SCRIPT_NAME --dry-run
    $SCRIPT_NAME --config /path/to/config.conf
    $SCRIPT_NAME --list
    $SCRIPT_NAME --verify backup_2026-05-27

EOF
    exit 0
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            usage
            ;;
        -v|--version)
            echo "Backup Solution $VERSION"
            exit 0
            ;;
        -d|--dry-run)
            log INFO "Performing dry run..."
            validate_prerequisites
            check_disk_space
            log INFO "Dry run completed successfully"
            exit 0
            ;;
        -c|--config)
            if [ -f "$2" ]; then
                source "$2"
                log INFO "Loaded configuration from $2"
                shift
            else
                log ERROR "Configuration file not found: $2"
                exit 1
            fi
            ;;
        -l|--list)
            echo "Available backups:"
            ls -1 "$BACKUP_DEST" | grep "^backup_" || echo "No backups found"
            exit 0
            ;;
        --verify)
            if [ -d "${BACKUP_DEST}/$2" ]; then
                log INFO "Verifying backup: $2"
                cd "${BACKUP_DEST}/$2"
                if sha256sum -c checksum.sha256 2>/dev/null; then
                    log INFO "Backup verification passed"
                    cd - >/dev/null
                else
                    log ERROR "Backup verification failed"
                    cd - >/dev/null
                    exit 1
                fi
            else
                log ERROR "Backup not found: $2"
                exit 1
            fi
            exit 0
            ;;
        *)
            log ERROR "Unknown option: $1"
            usage
            ;;
    esac
    shift
done


if [ $# -eq 0 ]; then
    main
fi