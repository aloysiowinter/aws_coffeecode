#!/bin/bash
set -e

# Output header for logging in CodeDeploy Console
echo "=== STARTING AFTER INSTALL HOOK ==="

# Set ownership to Apache user and group (usually 'apache' on Amazon Linux)
echo "Setting owner of /var/www/html to apache:apache..."
chown -R apache:apache /var/www/html

# Set directory permissions to 755 (read/write/execute for owner, read/execute for others)
echo "Setting directory permissions to 755..."
find /var/www/html -type d -exec chmod 755 {} \;

# Set file permissions to 644 (read/write for owner, read for others)
echo "Setting file permissions to 644..."
find /var/www/html -type f -exec chmod 644 {} \;

echo "=== AFTER INSTALL HOOK COMPLETED SUCCESSFULLY ==="
