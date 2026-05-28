
# DataVault : Professional Backup Solution 

A comprehensive, enterprise-grade backup script with compression, encryption, logging, incremental backup capabilities, and multi-channel notifications.

## 📋 Table of Contents
- [Overview](#overview)
- [Features](#features)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Configuration](#configuration)
- [Usage](#usage)
- [Command Line Options](#command-line-options)
- [Backup Structure](#backup-structure)
- [Restore Procedures](#restore-procedures)
- [Automation](#automation)
- [Security](#security)
- [Troubleshooting](#troubleshooting)
- [Performance Tuning](#performance-tuning)
- [Best Practices](#best-practices)

## Overview

The Professional Backup Solution is a robust, feature-rich backup script designed for enterprise environments. It provides encrypted, compressed backups with integrity checking, retention policies, and comprehensive logging.
  
**License:** GNU GENERAL PUBLIC LICENSE  
**Author:** M0G3H

This Tool is ready for:

    🏢 Enterprise environments

    ☁️ Cloud servers

    🖥️ Production systems

    📦 Docker containers

    🔧 DevOps pipelines

## Features

### Core Features
- ✅ **Multi-format Compression** - Supports zstd, gzip, bzip2, xz
- ✅ **Strong Encryption** - AES256, AES192, AES (AES128), and TWOFISH symmetric encryption
- ✅ **Integrity Verification** - SHA256 checksums for all backups
- ✅ **Retention Policies** - Daily, weekly, monthly rotation
- ✅ **Incremental Ready** - Architecture supports incremental backups
- ✅ **Disk Space Checking** - Prevents backup failures due to insufficient space

### Security Features
- 🔐 **Password-based Encryption** - Secure symmetric encryption
- 🔑 **Separate Key/Password Files** - Supports both key and passphrase
- ✅ **Checksum Validation** - Detect corruption or tampering
- 🔒 **Root Privilege Handling** - Proper permission management

### Monitoring & Reporting
- 📝 **Comprehensive Logging** - Detailed logs with timestamps
- 📊 **Performance Metrics** - CPU, memory, disk usage tracking
- 📧 **Email Notifications** - SMTP support for backup reports
- 💬 **Slack Integration** - Real-time notifications
- 🎨 **Color-coded Output** - Easy-to-read console output

### Operational Features
- 🔄 **Automatic Cleanup** - Removes old backups based on retention
- ⚡ **Performance Tuning** - Nice and ionice support
- 🚀 **Parallel Processing** - Multi-core aware
- 🛡️ **Error Handling** - Graceful failure recovery
- 📦 **Metadata Storage** - JSON format backup information

## Prerequisites

### Required Packages
```bash
# Ubuntu/Debian
sudo apt update
sudo apt install -y tar gpg curl rsync jq zstd bc

# CentOS/RHEL
sudo yum install -y tar gnupg2 curl rsync jq zstd bc

# Arch Linux
sudo pacman -S tar gnupg curl rsync jq zstd bc
```

### System Requirements
- **OS:** Linux (any distribution)
- **Disk Space:** At least 1.5x the size of data being backed up
- **Memory:** Minimum 512MB (1GB+ recommended for large backups)
- **CPU:** Any modern processor (multi-core for better performance)

## Installation

### 1. Download the Script
```bash
# Create directory
mkdir -p ~/datavault
cd ~/datavault

# Download or copy datavault.sh to this directory
chmod +x datavault.sh
```

### 2. Create Backup Directory
```bash
sudo mkdir -p /backup/storage
sudo chmod 755 /backup/storage
```

### 3. Setup Encryption (Optional)
```bash
# Create password file
sudo mkdir -p /etc/backup
sudo openssl rand -base64 32 | sudo tee /etc/backup/backup.pass
sudo chmod 600 /etc/backup/backup.pass
```

### 4. Test the Installation
```bash
# Dry run to verify setup
sudo ./datavault.sh --dry-run

# Check version
./datavault.sh --version
```

## Configuration

### Configuration Variables

Edit the script directly or use a custom config file:

```bash
# Backup Sources - Directories to backup
BACKUP_SOURCES=(
    "/etc"                          # System configuration
    "/home/user/nginx"              # User data
    "/var/www"                      # Web files
    "/opt/application"              # Application data
)

# Backup Destination
BACKUP_DEST="/backup/storage"       # Where backups are stored

# Exclude Patterns - Files/directories to skip
EXCLUDE_PATTERNS=(
    "*.tmp"                         # Temporary files
    "*.log"                         # Log files
    "node_modules"                  # Node.js dependencies
    ".git"                          # Git repositories
    "__pycache__"                   # Python cache
    "*.pyc"                         # Python compiled files
    "*.cache"                       # Cache directories
    "Trash"                         # Trash folders
    "Downloads"                     # Download directories
)

# Compression Settings
COMPRESSION_TYPE="zstd"             # Options: zstd, gzip, bzip2, xz
COMPRESSION_LEVEL=3                 # zstd: 1-19, gzip: 1-9

# zstd Levels:
#   1-3   : Fast compression, moderate ratio
#   4-6   : Balanced (recommended)
#   7-9   : High compression, slower
#   10-19 : Maximum compression, very slow

# gzip Levels:
#   1     : Fastest, lowest compression
#   6     : Default (good balance)
#   9     : Best compression, slowest

# Encryption Settings
ENCRYPTION_ENABLED=true             # Enable/disable encryption
ENCRYPTION_ALGORITHM="AES256"       # Supported: AES256, AES192, AES128
ENCRYPTION_KEY_FILE="/etc/backup/backup.key"
ENCRYPTION_PASS_FILE="/etc/backup/backup.pass"

# Retention Policy (days)
RETENTION_DAILY=7                   # Keep daily backups for 7 days
RETENTION_WEEKLY=4                  # Keep weekly backups for 4 weeks
RETENTION_MONTHLY=3                 # Keep monthly backups for 3 months

# Notification Settings
NOTIFICATION_ENABLED=false          # Enable/disable notifications
NOTIFICATION_METHOD="email"         # Options: email, slack, webhook

# Email Configuration (if NOTIFICATION_ENABLED=true)
EMAIL_FROM="backup@company.com"
EMAIL_TO="admin@company.com"
EMAIL_SUBJECT="Backup Report - $(date +"%Y-%m-%d")"
SMTP_SERVER="smtp.company.com"
SMTP_PORT=587

# Slack Configuration (optional)
SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"

# Performance Settings
MAX_PARALLEL_JOBS=$(nproc)          # Number of CPU cores
NICE_LEVEL=10                       # CPU priority (19=lowest, -20=highest)
IONICE_LEVEL=3                      # I/O priority (0-7, lower=higher)
```

### Using a Custom Configuration File

Create a separate config file:

```bash
# Create config file
cat > /etc/backup/backup.conf << 'EOF'
BACKUP_SOURCES=(
    "/etc"
    "/home"
    "/var/www"
)
BACKUP_DEST="/mnt/backup"
ENCRYPTION_ENABLED=false
RETENTION_DAILY=14
EOF

# Use with script
sudo ./datavault.sh --config /etc/backup/backup.conf
```

## Usage

### Basic Commands

```bash
# Display help
./datavault.sh --help

# Show version
./datavault.sh --version

# Perform dry run (test without backup)
sudo ./datavault.sh --dry-run

# Run full backup
sudo ./datavault.sh

# List all backups
sudo ./datavault.sh --list

# Verify a backup
sudo ./datavault.sh --verify backup_vm-1_2026-05-27_11-48-48
```

### Examples

```bash
# Backup with custom config
sudo ./datavault.sh --config /path/to/my-backup.conf

# Run backup and log output
sudo ./datavault.sh 2>&1 | tee backup.log

# Backup specific directories only (using config file)
echo 'BACKUP_SOURCES=("/important/data")' > /tmp/quick.conf
sudo ./datavault.sh --config /tmp/quick.conf
```

## Command Line Options

| Option | Short | Long | Description | Requires Sudo |
|--------|-------|------|-------------|---------------|
| Help | `-h` | `--help` | Display help message | No |
| Version | `-v` | `--version` | Show version information | No |
| Dry Run | `-d` | `--dry-run` | Test without creating backup | Yes |
| Config | `-c` | `--config FILE` | Use custom configuration file | Yes* |
| List | `-l` | `--list` | List all available backups | Yes |
| Verify | - | `--verify BACKUP` | Verify backup integrity | Yes |

*\*Depends on backup destination permissions*

## Backup Structure

### Directory Layout
```
/backup/storage/
├── backup_hostname_YYYY-MM-DD_HH-MM-SS/
│   ├── backup_info.json                    # Metadata
│   ├── backup_hostname_YYYY-MM-DD_HH-MM-SS.tar.zstd.gpg  # Encrypted backup
│   └── checksum.sha256                     # Integrity checksum
├── backup_hostname_YYYY-MM-DD_HH-MM-SS_2/
└── ...
```

### Metadata File Example
```json
{
    "backup_name": "backup_vm-1_2026-05-27_11-48-48",
    "timestamp": "2026-05-27T11:48:48+00:00",
    "hostname": "vm-1",
    "user": "root",
    "compression": "zstd",
    "encryption": true,
    "sources": ["/home/user/haproxy"]
}
```

### Log Files Location
```
/var/log/backup/
├── backup_YYYY-MM-DD.log        # Backup execution logs
└── metrics_YYYY-MM-DD.json      # System metrics
```

## Restore Procedures

### Decrypt and Extract

```bash
# Method 1: Restore everything
cd /backup/storage/backup_vm-1_2026-05-27_11-48-48/
sudo gpg --batch --yes --passphrase-file /etc/backup/backup.pass \
    -d backup_vm-1_2026-05-27_11-48-48.tar.zstd.gpg | \
    sudo tar --zstd -x -C /

# Method 2: Restore to different location
sudo gpg --batch --yes --passphrase-file /etc/backup/backup.pass \
    -d backup_vm-1_2026-05-27_11-48-48.tar.zstd.gpg | \
    sudo tar --zstd -x -C /restore/location/

# Method 3: Restore specific files
sudo gpg --batch --yes --passphrase-file /etc/backup/backup.pass \
    -d backup_vm-1_2026-05-27_11-48-48.tar.zstd.gpg | \
    sudo tar --zstd -x -C / -v etc/hosts home/user/haproxy/Makefile

# Method 4: List contents without extracting
sudo gpg --batch --yes --passphrase-file /etc/backup/backup.pass \
    -d backup_vm-1_2026-05-27_11-48-48.tar.zstd.gpg | \
    sudo tar --zstd -t | less
```

### Step-by-Step Restore

```bash
# 1. List available backups
sudo ./datavault.sh --list

# 2. Verify backup integrity
sudo ./datavault.sh --verify backup_vm-1_2026-05-27_11-48-48

# 3. Create restore directory
sudo mkdir -p /tmp/restore-test

# 4. Extract backup
cd /backup/storage/backup_vm-1_2026-05-27_11-48-48/
sudo gpg -d backup_vm-1_2026-05-27_11-48-48.tar.zstd.gpg | \
    sudo tar --zstd -x -C /tmp/restore-test/

# 5. Verify restored files
ls -la /tmp/restore-test/
```

## Automation

### Cron Jobs

```bash
# Edit crontab
sudo crontab -e

# Schedule Examples
0 1 * * * /path/to/datavault.sh → Runs daily at 1:00 AM.

0 2 * * 0 /path/to/datavault.sh → Runs weekly on Sunday at 2:00 AM.

0 3 1 * * /path/to/datavault.sh → Runs on the 1st of every month at 3:00 AM.
```

### Systemd Timer (Alternative to Cron)

Create service file:
```bash
# /etc/systemd/system/backup.service
[Unit]
Description=Professional Backup Service

[Service]
Type=oneshot
ExecStart=/path/to/datavault.sh
User=root
Group=root
```

Create timer file:
```bash
# /etc/systemd/system/backup.timer
[Unit]
Description=Backup Timer

[Timer]
OnCalendar=daily
Persistent=true

[Install]
WantedBy=timers.target
```

Enable timer:
```bash
sudo systemctl daemon-reload
sudo systemctl enable backup.timer
sudo systemctl start backup.timer
```

## Security

### Encryption Best Practices

```bash
# Generate strong password
sudo openssl rand -base64 32 | sudo tee /etc/backup/backup.pass

# Set proper permissions
sudo chmod 600 /etc/backup/backup.pass
sudo chown root:root /etc/backup/backup.pass

# Backup the password file separately (safe location)
sudo gpg -c /etc/backup/backup.pass  # Encrypt it with different password
```

### Offsite Backup Strategy

```bash
# Sync backups to remote server
rsync -avz /backup/storage/ user@remote-server:/backup/

# Or using rclone for cloud storage
rclone sync /backup/storage/ remote:backup-bucket/

# Encrypt before sending to cloud
rclone copy /backup/storage/ remote:backup-bucket/ --suffix .enc
```

### Backup Verification

```bash
# Regular integrity checks (add to cron)
0 4 * * * /path/to/datavault.sh --verify $(ls -t /backup/storage/ | head -1)
```

## Troubleshooting

### Common Issues and Solutions

| Issue | Possible Cause | Solution |
|-------|---------------|----------|
| Permission denied | Not running as root | Use `sudo` |
| Encryption failed | Invalid algorithm | Change to `AES256` |
| No space left | Disk full | Clean old backups, increase space |
| GPG not found | Missing package | `sudo apt install gnupg` |
| zstd not found | Missing package | `sudo apt install zstd` |
| Tar failed | Source directory missing | Check BACKUP_SOURCES paths |
| Checksum failed | Backup corrupted | Restore from previous backup |

### Debug Mode

```bash
# Enable debug output
bash -x datavault.sh

# Check specific section
bash -n datavault.sh  # Syntax check only

# View detailed logs
sudo tail -f /var/log/backup/backup_$(date +"%Y-%m-%d").log
```

### Performance Issues

```bash
# Lower priority for backups (in script)
NICE_LEVEL=19          # Lowest CPU priority
IONICE_LEVEL=7         # Lowest I/O priority

# Or use different compression
COMPRESSION_TYPE="gzip"   # Faster than zstd at high levels
COMPRESSION_LEVEL=1       # Fastest compression

# Limit backup sources temporarily
BACKUP_SOURCES=("/critical-data-only")
```

## Performance Tuning

### Compression Speed vs Ratio

| Type | Level | Speed | Ratio | Use Case |
|------|-------|-------|-------|----------|
| zstd | 1 | Fastest | Low | Daily backups, large data |
| zstd | 3 | Fast | Medium | **Recommended default** |
| zstd | 6 | Medium | High | Weekly backups |
| zstd | 19 | Slow | Highest | Archival, infrequent |
| gzip | 1 | Fast | Low | Quick backups |
| gzip | 6 | Medium | Medium | Good balance |
| gzip | 9 | Slow | High | Archival |

### Resource Limits

```bash
# CPU limit (if using systemd)
CPUQuota=50%  # Limit to 50% CPU

# Memory limit
MemoryMax=1G

# I/O priority (already in script)
IONICE_LEVEL=7  # Lowest priority
```

## Best Practices

### 1. Backup Strategy
- 📅 **Daily backups** for critical data
- 📆 **Weekly backups** for full system
- 📅 **Monthly archives** for long-term retention
- 🔄 **Offsite copies** for disaster recovery

### 2. Testing
```bash
# Monthly restore test
sudo mkdir /tmp/restore-test
sudo ./datavault.sh --verify $(ls -t /backup/storage/ | head -1)
# Verify checksum
# Test restore a single file
```

### 3. Monitoring
```bash
# Monitor backup health
watch -n 3600 'ls -lht /backup/storage/ | head -10'

# Check disk usage
df -h /backup/storage

# Set up alerts (in script)
NOTIFICATION_ENABLED=true
EMAIL_TO="admin@company.com"
```

### 4. Maintenance
```bash
# Monthly cleanup of old logs
find /var/log/backup -name "*.log" -mtime +90 -delete
find /var/log/backup -name "*.json" -mtime +90 -delete

# Check backup integrity weekly
0 5 * * 1 for d in /backup/storage/backup_*; do sudo ./datavault.sh --verify $(basename $d); done
```

## Support and Contributing

### Reporting Issues
- Check logs in `/var/log/backup/`
- Run with debug: `bash -x datavault.sh`
- Include script version and OS info

### Feature Requests
- Add cloud storage support
- Implement incremental backups
- Add web dashboard
- Support for database backups

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Version History

- **v2.5** (2026-05-27) - Fixed verification, improved argument handling
- **v2.4** - Added checksum support, fixed encryption
- **v2.3** - Improved compression handling
- **v2.0** - Initial enterprise release

## Acknowledgments

- Thanks to the open-source community
- Built with standard Linux tools
- Inspired by enterprise backup solutions

---

**For production use, always test restore procedures before relying on backups!**
```

This README provides comprehensive documentation for your professional backup solution, covering everything from installation to advanced usage and best practices.
