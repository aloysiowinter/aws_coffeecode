#!/bin/bash
set -e

# Output header for logging in CodeDeploy Console
echo "=== STARTING APPLICATION START HOOK ==="

# Enable httpd service to make sure it starts on boot
echo "Enabling Apache httpd service..."
systemctl enable httpd

# Restart httpd service to pick up any configuration and load the fresh site
echo "Restarting Apache httpd service..."
systemctl restart httpd

# Check if Apache is running
if systemctl is-active --quiet httpd; then
    echo "Apache HTTP Server is active and running!"
    echo "=== APPLICATION START HOOK COMPLETED SUCCESSFULLY ==="
else
    echo "Error: Apache HTTP Server failed to start." >&2
    exit 1
fi
