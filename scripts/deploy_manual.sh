#!/bin/bash
set -e

# Design Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== STARTING MANUAL DEPLOYMENT WORKFLOW ===${NC}"

# Define constants
APPLICATION_NAME="CoffeeCodeApplication"
DEPLOYMENT_GROUP_NAME="CoffeeCodeDeploymentGroup"
ZIP_NAME="coffeecode-app.zip"

# Step 1: Resolve the S3 Artifact Bucket Name
echo -e "${YELLOW}Resolving S3 artifact bucket name from CloudFormation...${NC}"
S3_BUCKET=""
for STACK in "coffeecode-pipeline-stack" "coffeecode-site-stack"; do
  S3_BUCKET=$(aws cloudformation describe-stacks --stack-name "$STACK" --query "Stacks[0].Outputs[?OutputKey=='ArtifactBucketName'].OutputValue" --output text 2>/dev/null)
  if [ -n "$S3_BUCKET" ] && [ "$S3_BUCKET" != "None" ]; then
    echo -e "Found bucket in stack ${BLUE}$STACK${NC}: ${GREEN}$S3_BUCKET${NC}"
    break
  fi
done

if [ -z "$S3_BUCKET" ] || [ "$S3_BUCKET" == "None" ]; then
  # Search all stacks as a fallback
  S3_BUCKET=$(aws cloudformation describe-stacks --query "Stacks[].Outputs[?OutputKey=='ArtifactBucketName'].OutputValue" --output text 2>/dev/null | tr '\t' '\n' | head -n 1)
fi

if [ -z "$S3_BUCKET" ] || [ "$S3_BUCKET" == "None" ] || [ "$S3_BUCKET" == "null" ]; then
  echo -e "${RED}Error: Could not resolve S3 artifact bucket from CloudFormation outputs.${NC}"
  echo -e "Please ensure your CloudFormation stack is deployed and contains the 'ArtifactBucketName' output."
  exit 1
fi

# Step 2: Package the website and deploy scripts
echo -e "${YELLOW}Creating deployment ZIP archive (${ZIP_NAME})...${NC}"

if [ ! -d "site" ]; then
  echo -e "${RED}Error: site/ directory not found.${NC}"
  echo "The website files must exist and must not be ignored by Git."
  exit 1
fi

if [ ! -f "site/index.html" ]; then
  echo -e "${RED}Error: site/index.html not found.${NC}"
  exit 1
fi

if [ ! -f "site/styles.css" ]; then
  echo -e "${YELLOW}Warning: site/styles.css not found.${NC}"
fi

if [ -f "$ZIP_NAME" ]; then
  rm "$ZIP_NAME"
fi

# Zip appspec.yml, scripts directory, and site directory
zip -r "$ZIP_NAME" appspec.yml scripts/ site/ -x "*.git*" -x "$ZIP_NAME" > /dev/null

echo -e "${GREEN}ZIP archive created successfully.${NC}"

# Step 3: Upload ZIP to S3
echo -e "${YELLOW}Uploading ${ZIP_NAME} to S3 bucket ${S3_BUCKET}...${NC}"
aws s3 cp "$ZIP_NAME" "s3://${S3_BUCKET}/${ZIP_NAME}"

# Step 4: Create deployment in CodeDeploy
echo -e "${YELLOW}Triggering deployment in CodeDeploy (App: ${APPLICATION_NAME}, Group: ${DEPLOYMENT_GROUP_NAME})...${NC}"
DEPLOYMENT_ID=$(aws deploy create-deployment \
  --application-name "$APPLICATION_NAME" \
  --deployment-group-name "$DEPLOYMENT_GROUP_NAME" \
  --s3-location bucket="$S3_BUCKET",key="$ZIP_NAME",bundleType="zip" \
  --query "deploymentId" \
  --output text)

echo -e "${GREEN}Deployment successfully triggered!${NC}"
echo -e "Deployment ID: ${BLUE}${DEPLOYMENT_ID}${NC}"

# Step 5: Wait for deployment success
echo -e "${YELLOW}Waiting for deployment to complete... (This may take 1-2 minutes)${NC}"

# We monitor the status
STATUS="Pending"
while [ "$STATUS" == "Pending" ] || [ "$STATUS" == "InProgress" ] || [ "$STATUS" == "Queued" ]; do
  sleep 5
  STATUS=$(aws deploy get-deployment --deployment-id "$DEPLOYMENT_ID" --query "deploymentInfo.status" --output text)
  echo -e "Current Status: ${YELLOW}${STATUS}${NC}"
done

if [ "$STATUS" == "Succeeded" ]; then
  echo -e "${GREEN}=======================================${NC}"
  echo -e "${GREEN}✓ DEPLOYMENT SUCCEEDED SUCCESSFULLY!   ${NC}"
  echo -e "${GREEN}=======================================${NC}"
  
  # Print Website URL
  WEBSITE_URL=$(aws cloudformation describe-stacks --query "Stacks[].Outputs[?OutputKey=='WebsiteURL'].OutputValue" --output text 2>/dev/null | tr '\t' '\n' | head -n 1)
  if [ -n "$WEBSITE_URL" ] && [ "$WEBSITE_URL" != "None" ]; then
    echo -e "Access your website at: ${BLUE}${WEBSITE_URL}${NC}"
  fi
else
  echo -e "${RED}=======================================${NC}"
  echo -e "${RED}✗ DEPLOYMENT FAILED! Status: ${STATUS}  ${NC}"
  echo -e "${RED}=======================================${NC}"
  echo -e "Check CodeDeploy deployment logs in AWS Console or EC2 instance under:"
  echo -e "  /var/log/aws/codedeploy-agent/codedeploy-agent.log"
  exit 1
fi

# Clean up local zip
if [ -f "$ZIP_NAME" ]; then
  rm "$ZIP_NAME"
fi
