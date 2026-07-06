#!/bin/bash
set -euo pipefail

# Design Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== STARTING MANUAL DEPLOYMENT WORKFLOW ===${NC}"

# Define constants
REGION="us-east-1"
STACK_NAME="coffeecode-site-stack"
APPLICATION_NAME="CoffeeCodeApplication"
DEPLOYMENT_GROUP_NAME="CoffeeCodeDeploymentGroup"
ZIP_NAME="coffeecode-app.zip"
S3_KEY="coffeecode-app.zip"

# Step 1: Resolve the S3 Artifact Bucket Name
echo -e "${YELLOW}Resolving S3 artifact bucket name from CloudFormation stack '${STACK_NAME}'...${NC}"
S3_BUCKET=$(aws cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[?OutputKey=='ArtifactBucketName'].OutputValue" \
  --output text \
  --region "$REGION")

if [ -z "$S3_BUCKET" ] || [ "$S3_BUCKET" = "None" ] || [ "$S3_BUCKET" = "null" ]; then
  echo -e "${RED}Error: S3 artifact bucket value is empty, None, or null.${NC}"
  exit 1
fi
echo -e "Resolved S3 Bucket: ${GREEN}${S3_BUCKET}${NC}"

# Step 2: Validate required files and directories
echo -e "${YELLOW}Validating required files and directories...${NC}"

declare -a REQUIRED_FILES=(
  "appspec.yml"
  "scripts/before_install.sh"
  "scripts/after_install.sh"
  "scripts/start_server.sh"
  "site"
  "site/index.html"
  "site/styles.css"
)

for ITEM in "${REQUIRED_FILES[@]}"; do
  if [ ! -e "$ITEM" ]; then
    echo -e "${RED}Error: Required file or directory '${ITEM}' is missing.${NC}"
    exit 1
  fi
done
echo -e "${GREEN}All required files and directories validated successfully.${NC}"

# Step 3: Remove old ZIP if it exists
echo -e "${YELLOW}Removing old ZIP archive if exists...${NC}"
rm -f "$ZIP_NAME"

# Step 4: Create deployment ZIP
echo -e "${YELLOW}Creating deployment ZIP archive (${ZIP_NAME})...${NC}"
zip -r "$ZIP_NAME" appspec.yml scripts/ site/ -x "*.git*" -x "$ZIP_NAME" > /dev/null
echo -e "${GREEN}ZIP archive created successfully.${NC}"

# Step 5: Upload ZIP to S3
echo -e "${YELLOW}Uploading ${ZIP_NAME} to S3 bucket ${S3_BUCKET}...${NC}"
aws s3 cp "$ZIP_NAME" "s3://${S3_BUCKET}/${S3_KEY}" --region "$REGION"
echo -e "${GREEN}ZIP uploaded to S3 successfully.${NC}"

# Step 6: Trigger CodeDeploy deployment
echo -e "${YELLOW}Triggering deployment in CodeDeploy (App: ${APPLICATION_NAME}, Group: ${DEPLOYMENT_GROUP_NAME})...${NC}"
DEPLOYMENT_ID=$(aws deploy create-deployment \
  --application-name "$APPLICATION_NAME" \
  --deployment-group-name "$DEPLOYMENT_GROUP_NAME" \
  --s3-location bucket="$S3_BUCKET",key="$S3_KEY",bundleType="zip" \
  --query "deploymentId" \
  --output text \
  --region "$REGION")

echo -e "Deployment successfully triggered! Deployment ID: ${BLUE}${DEPLOYMENT_ID}${NC}"

# Step 7: Poll deployment status
echo -e "${YELLOW}Polling deployment status... (This may take a minute or two)${NC}"

while true; do
  STATUS=$(aws deploy get-deployment \
    --deployment-id "$DEPLOYMENT_ID" \
    --region "$REGION" \
    --query "deploymentInfo.status" \
    --output text)
    
  echo -e "Current Status: ${YELLOW}${STATUS}${NC}"
  
  if [ "$STATUS" = "Succeeded" ]; then
    echo -e "${GREEN}=======================================${NC}"
    echo -e "${GREEN}Deployment succeeded${NC}"
    echo -e "${GREEN}=======================================${NC}"
    
    # Retrieve and print the Website URL
    WEBSITE_URL=$(aws cloudformation describe-stacks \
      --stack-name "$STACK_NAME" \
      --query "Stacks[0].Outputs[?OutputKey=='WebsiteURL'].OutputValue" \
      --output text \
      --region "$REGION")
    
    echo -e "Access your website at: ${BLUE}${WEBSITE_URL}${NC}"
    break
  elif [ "$STATUS" = "Failed" ] || [ "$STATUS" = "Stopped" ]; then
    echo -e "${RED}=======================================${NC}"
    echo -e "${RED}Deployment failed with status: ${STATUS}${NC}"
    echo -e "${RED}=======================================${NC}"
    echo -e "To view full deployment info, run the following debug command:"
    echo -e "  ${BLUE}aws deploy get-deployment --deployment-id \"${DEPLOYMENT_ID}\" --region \"${REGION}\"${NC}"
    exit 1
  fi
  sleep 5
done

# Clean up local zip
rm -f "$ZIP_NAME"
