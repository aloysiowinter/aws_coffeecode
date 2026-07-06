#!/bin/bash
set -e

# Output header for logging in CodeDeploy Console
echo "=== STARTING BEFORE INSTALL HOOK ==="

# Check if Apache httpd is installed, otherwise install it
if ! command -v httpd &> /dev/null; then
    echo "Apache HTTP Server (httpd) not found. Installing..."
    if command -v dnf &> /dev/null; then
        echo "Using dnf to install httpd..."
        dnf install -y httpd
    elif command -v yum &> /dev/null; then
        echo "Using yum to install httpd..."
        yum install -y httpd
    else
        echo "Error: Neither dnf nor yum package manager found. Cannot install httpd." >&2
        exit 1
    fi
else
    echo "Apache HTTP Server (httpd) is already installed."
fi

# Clean /var/www/html to ensure there are no leftover files
echo "Cleaning web root directory (/var/www/html)..."
if [ -d /var/www/html ]; then
    # Remove files but keep the directory
    rm -rf /var/www/html/*
else
    echo "Creating web root directory..."
    mkdir -p /var/www/html
fi

echo "=== BEFORE INSTALL HOOK COMPLETED SUCCESSFULLY ==="
