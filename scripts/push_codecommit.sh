#!/bin/bash
set -euo pipefail

# Design Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== RUNNING CODECOMMIT SYNC SCRIPT ===${NC}"

# Step 1: Verify AWS credentials
echo -e "${YELLOW}Checking AWS Identity...${NC}"
if ! aws sts get-caller-identity > /dev/null 2>&1; then
  echo -e "${RED}Error: AWS CLI credentials are not configured or invalid.${NC}"
  echo -e "Please configure your credentials using 'aws configure' or set your AWS temporary session variables."
  exit 1
fi
echo -e "${GREEN}AWS Identity verified successfully.${NC}"

# Step 2: Configure Git CodeCommit remote if not present
echo -e "${YELLOW}Configuring Git CodeCommit Remote...${NC}"

# Configure CodeCommit HTTP credential helper globally
git config --global credential.helper '!aws codecommit credential-helper $@'
git config --global credential.UseHttpPath true

REPO_NAME="CoffeeCode"
REGION="us-east-1"
EXPECTED_URL="https://git-codecommit.${REGION}.amazonaws.com/v1/repos/${REPO_NAME}"

# Check if codecommit remote exists
if git remote | grep -q "^codecommit$"; then
  echo -e "Remote ${BLUE}codecommit${NC} already exists. Updating URL..."
  git remote set-url codecommit "$EXPECTED_URL"
else
  echo -e "Adding remote ${BLUE}codecommit${NC} pointing to: ${GREEN}${EXPECTED_URL}${NC}"
  git remote add codecommit "$EXPECTED_URL"
fi

# Step 3: Push code to CodeCommit
echo -e "${YELLOW}Pushing code to CodeCommit (Branch: main)...${NC}"
# Make sure branch is main
git branch -M main
git push -u codecommit main

echo -e "${GREEN}=======================================${NC}"
echo -e "${GREEN}✓ CODE PUSHED TO CODECOMMIT SUCCESSFUL!${NC}"
echo -e "${GREEN}=======================================${NC}"
