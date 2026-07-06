# CoffeeCode AWS Manual deployment with CodeDeploy

This learning project demonstrates how to deploy a responsive, static developer-themed website (**CoffeeCode**) onto an AWS EC2 instance. 

The infrastructure is provisioned using **AWS CloudFormation**, and the application files are deployed using **AWS CodeDeploy** via a manual S3-backed artifact deployment workflow.

---

## Table of Contents
1. [Project Overview](#project-overview)
2. [Project Structure](#project-structure)
3. [Architecture and Design](#architecture-and-design)
4. [Why CodePipeline Was Removed](#why-codepipeline-was-removed)
5. [Manual Deployment Workflow](#manual-deployment-workflow)
6. [Cloud9 Execution Guide](#cloud9-execution-guide)
7. [Testing and Verification](#testing-and-verification)
8. [Troubleshooting & Logs](#troubleshooting--logs)
9. [AWS Academy Limitations](#aws-academy-limitations)

---

## Project Overview

This project serves as a hands-on guide to implementing:
*   **Infrastructure as Code (CloudFormation)**: Automating the creation of the EC2 Instance, Security Group, and S3 Artifact Bucket.
*   **Manual Deployment automation**: Bundling, uploading, and deploying code using simple, reusable bash scripts.
*   **Security (No SSH/Port 22)**: Relying on Systems Manager (SSM) Session Manager for EC2 console access and CodeCommit credential helpers instead of SSH keys.
*   **Amazon Linux 2023**: Standard modern web hosting using Apache HTTP Server.

---

## Project Structure

```text
aws-restaurant-site/
├── cloudformation/
│   └── template.yaml      # CloudFormation template (EC2, Security Group, S3 bucket)
├── site/
│   ├── index.html         # HTML5 static CoffeeCode website
│   ├── styles.css         # Responsive CSS (warm coffee theme)
│   └── images/            # Site assets (coffee shop hero banner, etc.)
├── scripts/
│   ├── deploy_manual.sh   # [NEW] Script to zip, upload to S3, and trigger CodeDeploy
│   ├── push_codecommit.sh # [NEW] Script to configure Git helper and push to CodeCommit
│   ├── before_install.sh  # CodeDeploy Hook: Installs Apache and cleans web root
│   ├── after_install.sh   # CodeDeploy Hook: Sets owner and permissions
│   └── start_server.sh    # CodeDeploy Hook: Enables and restarts Apache httpd
├── appspec.yml            # CodeDeploy specification file
├── buildspec.yml          # CodeBuild configuration (kept only for reference)
└── README.md              # Project documentation and guide
```

---

## Architecture and Design

### 1. Security First
This project runs without opening Port 22 (SSH). Security groups are restricted to **Port 80 (HTTP)** inbound. Instead of SSH, we use **AWS Systems Manager (SSM) Session Manager** for shell access, which uses IAM permissions instead of SSH keys.

### 2. Website Design
The site utilizes a premium coffee shop design called **CoffeeCode** with a developer theme:
*   Built strictly with HTML5 and responsive vanilla CSS (no JS framework overhead).
*   Uses a rich, warm coffee palette (deep espresso brown, cream backdrops, caramel accents).
*   Contains programming puns on the menu items (e.g., *JavaScript Latte*, *Python Pour-Over*).

---

## Why CodePipeline Was Removed

Initially, this project was designed to automate code rollouts via AWS CodePipeline. However, **AWS Academy Learner Lab environments enforce strict IAM restrictions**:
*   The pre-existing IAM role `LabRole` **cannot** be assumed by the CodePipeline service principal (`codepipeline.amazonaws.com`).
*   Learner lab accounts are blocked from creating new IAM service roles.
*   Attempting to create the pipeline in the AWS Console fails because the console cannot provision the default pipeline service role (e.g., `AWSCodePipelineServiceRole-us-east-1-CoffeeCodePipeline`).
*   CodeBuild project creation (`codebuild:CreateProject`) is also explicitly denied in Learner Lab environments.

To guarantee out-of-the-box compatibility with AWS Academy, this project uses a **manual S3-backed CodeDeploy workflow**, which runs directly inside AWS Cloud9 and utilizes the pre-configured environment credentials.

---

## Manual Deployment Workflow

```mermaid
graph TD
    A[Local Work] -->|Push| B(GitHub Repository)
    B -->|Pull| C[AWS Cloud9 Environment]
    C -->|push_codecommit.sh| D(AWS CodeCommit Repository)
    C -->|deploy_manual.sh| E[ZIP Artifact]
    E -->|Upload| F(S3 Artifact Bucket)
    C -->|create-deployment| G(AWS CodeDeploy)
    G -->|Pulls ZIP from S3| F
    G -->|Deploys to| H(Amazon EC2 Instance)
```

1.  **Local Edit**: Developer edits the code locally.
2.  **GitHub Sync**: Developer pushes the code to GitHub.
3.  **Cloud9 Import**: Inside AWS Cloud9, the developer pulls from GitHub.
4.  **CodeCommit Sync**: Developer runs `push_codecommit.sh` in Cloud9 to sync the code to CodeCommit.
5.  **Manual Build & Upload**: Developer runs `deploy_manual.sh` in Cloud9, which:
    *   Compresses the code into a ZIP package.
    *   Uploads the ZIP package to the CloudFormation-created S3 artifact bucket.
    *   Invokes CodeDeploy to retrieve the ZIP and deploy it onto the target EC2 instance.

---

## Cloud9 Execution Guide (Run this in Cloud9)

After pulling the project from GitHub into your Cloud9 environment, run the following steps.

### Step 0: Track Static Website Files (Required)
The static website files under the `site/` folder must be tracked by Git and not ignored. Verify and commit them:
```bash
# Verify status and identify if any files are ignored
git status
git check-ignore -v site/index.html || true

# Force-add the site directory if it was previously ignored
git add -f site/

# Commit and push tracking changes to GitHub
git add .gitignore site/
git commit -m "fix: track static website files"
git push origin main

# Sync with CodeCommit and trigger deploy
./scripts/push_codecommit.sh
./scripts/deploy_manual.sh
```

### Step 1: Provision Infrastructure
Deploy the CloudFormation stack to provision the EC2 web server, security group, and S3 artifact bucket:
```bash
# Validate template syntax
aws cloudformation validate-template --template-body file://cloudformation/template.yaml

# Deploy the stack
aws cloudformation create-stack \
  --stack-name coffeecode-site-stack \
  --template-body file://cloudformation/template.yaml

# Wait for stack completion
aws cloudformation wait stack-create-complete --stack-name coffeecode-site-stack

# View Stack Outputs
aws cloudformation describe-stacks \
  --stack-name coffeecode-site-stack \
  --query "Stacks[0].Outputs" \
  --output table
```

### Step 2: Push to CodeCommit
Sync your workspace repository with CodeCommit (tracks the existing `CoffeeCode` repository):
```bash
# Mark push script as executable
chmod +x scripts/push_codecommit.sh

# Run push script
./scripts/push_codecommit.sh
```

### Step 3: Bundle and Deploy via CodeDeploy
Package your application, upload it to the S3 bucket, and execute CodeDeploy:
```bash
# Mark deploy script as executable
chmod +x scripts/deploy_manual.sh

# Run deployment script
./scripts/deploy_manual.sh
```
The script will output progress and wait for CodeDeploy to report a successful deployment.

---

## Testing and Verification

### 1. View Deployment Details
To check the latest deployment status manually using the CLI:
```bash
aws deploy list-deployments \
  --application-name CoffeeCodeApplication \
  --deployment-group-name CoffeeCodeDeploymentGroup \
  --max-items 5
```

### 2. Access the Website
Query the EC2 public DNS to test the website in your browser:
```bash
aws cloudformation describe-stacks \
  --stack-name coffeecode-site-stack \
  --query "Stacks[0].Outputs[?OutputKey=='WebsiteURL'].OutputValue" \
  --output text
```

---

## Troubleshooting & Logs

If you need to connect to the web server to investigate errors, connect using **SSM Session Manager** (no SSH key needed):
```bash
# Target the EC2 instance ID
INSTANCE_ID=$(aws cloudformation describe-stacks \
  --stack-name coffeecode-site-stack \
  --query "Stacks[0].Outputs[?OutputKey=='InstanceId'].OutputValue" \
  --output text)

aws ssm start-session --target $INSTANCE_ID
```

### Useful CLI Commands (Run inside SSM Session)
```bash
# Check web server status
sudo systemctl status httpd

# View HTTP server logs
tail -n 20 /var/log/httpd/error_log

# Check CodeDeploy agent logs
tail -n 50 /var/log/aws/codedeploy-agent/codedeploy-agent.log

# Check UserData initialization logs (if CodeDeploy agent failed to install)
cat /var/log/user-data.log
```

---

## AWS Academy Limitations

*   **IAM Restrictions**: Creating custom IAM resources is blocked. We reuse the pre-existing role `LabInstanceProfile` for EC2 and the temporary credentials in Cloud9 for CLI tasks.
*   **Cleanup**: To avoid charges, delete the stack when not in use:
    ```bash
    aws cloudformation delete-stack --stack-name coffeecode-site-stack
    ```
