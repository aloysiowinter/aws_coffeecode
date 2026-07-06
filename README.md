# CoffeeCode AWS CI/CD Pipeline Deployment

This project demonstrates how to set up a fully automated CI/CD pipeline to deploy a responsive, static developer-themed website (**CoffeeCode**) onto an AWS EC2 instance. 

The infrastructure is provisioned using **AWS CloudFormation**, and the pipeline automates deployments using **AWS CodeCommit**, **AWS CodePipeline**, and **AWS CodeDeploy** (bypassing CodeBuild to ensure compatibility with AWS Academy Learner Lab permission restrictions).

---

## Table of Contents
1. [Project Overview](#project-overview)
2. [Project Structure](#project-structure)
3. [Architecture and Design](#architecture-and-design)
4. [CI/CD Workflow](#cicd-workflow)
5. [Infrastructure Provisioning (Cloud9 / AWS CLI)](#infrastructure-provisioning-cloud9--aws-cli)
6. [Source Pushing & Pipeline Execution](#source-pushing--pipeline-execution)
7. [Testing and Verification](#testing-and-verification)
8. [Troubleshooting & Logs](#troubleshooting--logs)
9. [AWS Academy Limitations](#aws-academy-limitations)

---

## Project Overview

This project serves as a hands-on guide to implementing:
*   **Infrastructure as Code**: Automating resources (EC2, S3, CodeCommit, CodePipeline, CodeDeploy) using a single CloudFormation template.
*   **Git-Driven CI/CD**: Pushing changes to AWS CodeCommit triggers CodePipeline, which pulls the code and triggers CodeDeploy to deploy to the web server automatically.
*   **Security (No SSH/Port 22)**: Relying on Systems Manager (SSM) Session Manager for EC2 console access and CodeCommit credential helpers instead of SSH keys.
*   **Amazon Linux 2023**: Standard modern web hosting using Apache HTTP Server.

---

## Project Structure

```text
aws-restaurant-site/
├── cloudformation/
│   └── template.yaml      # CloudFormation template (EC2, CodePipeline, CodeCommit, etc.)
├── site/
│   ├── index.html         # Responsive HTML5 CoffeeCode website
│   ├── styles.css         # Responsive CSS (warm coffee theme)
│   └── images/            # Assets (coffee shop hero banner, etc.)
├── scripts/
│   ├── before_install.sh  # CodeDeploy Hook: Installs Apache and cleans web root
│   ├── after_install.sh   # CodeDeploy Hook: Sets owner and file/folder permissions
│   └── start_server.sh    # CodeDeploy Hook: Enables and restarts Apache httpd
├── appspec.yml            # CodeDeploy specification file
├── buildspec.yml          # CodeBuild packaging configuration (kept for reference; not used by the simplified pipeline)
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

## CI/CD Workflow

```mermaid
graph TD
    A[Local Work] -->|Push| B(GitHub Repository)
    B -->|Pull| C[AWS Cloud9 Environment]
    C -->|Push| D(AWS CodeCommit Repository)
    D -->|Poll Trigger| E(AWS CodePipeline)
    E -->|1. Source| D
    E -->|2. Deploy| H(AWS CodeDeploy)
    H -->|Deploys to| I(Amazon EC2 Instance)
```

1.  **Local Edit**: Developer edits the code locally.
2.  **GitHub Sync**: Developer pushes the code to GitHub.
3.  **Cloud9 Import**: Inside AWS Cloud9, the developer pulls from GitHub.
4.  **AWS Push**: The developer pushes from Cloud9 to AWS CodeCommit.
5.  **CodePipeline Trigger**: Pushing to CodeCommit automatically triggers AWS CodePipeline.
6.  **CodeDeploy Rollout**: CodePipeline pulls the source code directly from CodeCommit and passes it to CodeDeploy, which copies files from `site/` to `/var/www/html/` on the EC2 instance and executes the lifecycle scripts.

---

## Infrastructure Provisioning (Run this in Cloud9)

After pulling the project from GitHub into Cloud9, execute these commands to validate and provision the stack.

### 1. Template Validation
```bash
aws cloudformation validate-template --template-body file://cloudformation/template.yaml
```

### 2. Create the Stack
```bash
aws cloudformation create-stack \
  --stack-name coffeecode-pipeline-stack \
  --template-body file://cloudformation/template.yaml \
  --capabilities CAPABILITY_IAM CAPABILITY_NAMED_IAM
```

### 3. Monitor Provisioning
```bash
aws cloudformation wait stack-create-complete --stack-name coffeecode-pipeline-stack
```

### 4. Retrieve Outputs
After the stack creation finishes, run this command to inspect details (including clone URL and website URL):
```bash
aws cloudformation describe-stacks \
  --stack-name coffeecode-pipeline-stack \
  --query "Stacks[0].Outputs" \
  --output table
```

---

## Source Pushing & Pipeline Execution (Run this in Cloud9)

### 1. Configure CodeCommit Remote
Configure the AWS credential helper for Git so you don't need username/password or SSH keys, and add CodeCommit as a remote repository:
```bash
git config --global credential.helper '!aws codecommit credential-helper $@'
git config --global credential.UseHttpPath true

# Retrieve CodeCommit Clone URL dynamically from CloudFormation outputs
CODECOMMIT_URL=$(aws cloudformation describe-stacks \
  --stack-name coffeecode-pipeline-stack \
  --query "Stacks[0].Outputs[?OutputKey=='CodeCommitCloneUrlHttp'].OutputValue" \
  --output text)

git remote add codecommit $CODECOMMIT_URL
```

### 2. Push Code
Ensure the branch is named `main` and push the code:
```bash
git branch -M main
git push -u codecommit main
```
> [!NOTE]
> Pushing to CodeCommit triggers CodePipeline. This will resolve the initial pipeline failure that occurred when the stack was created with an empty repository.

---

## Testing and Verification

### 1. Check Pipeline Status (Run this in Cloud9)
Query the execution status of the pipeline:
```bash
aws codepipeline list-pipeline-executions --pipeline-name CoffeeCodePipeline --max-items 1
```

### 2. Check CodeDeploy Status (Run this in Cloud9)
Query the deployment status of CodeDeploy:
```bash
aws deploy list-deployments \
  --application-name CoffeeCodeApplication \
  --deployment-group-name CoffeeCodeDeploymentGroup \
  --max-items 1
```

### 3. Access the Website
Query the EC2 public DNS to test the website in your browser:
```bash
aws cloudformation describe-stacks \
  --stack-name coffeecode-pipeline-stack \
  --query "Stacks[0].Outputs[?OutputKey=='WebsiteURL'].OutputValue" \
  --output text
```

---

## Troubleshooting & Logs

If you need to connect to the web server to investigate errors, connect using **SSM Session Manager** (no SSH key needed):
```bash
# Target the EC2 instance ID
INSTANCE_ID=$(aws cloudformation describe-stacks \
  --stack-name coffeecode-pipeline-stack \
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

*   **CodeBuild Restriction**: AWS Academy Learner Labs enforce an explicit deny policy on `codebuild:CreateProject`. To bypass this, the pipeline was simplified to remove the CodeBuild stage completely, allowing the CodeCommit source artifact to be deployed directly via CodeDeploy.
*   **IAM Policies & Roles**: Creating custom IAM resources is prohibited in learner accounts. To prevent authorization failures, all pipeline stages reuse the pre-existing role `LabRole` (`arn:aws:iam::${AWS::AccountId}:role/LabRole`), and the EC2 instance uses `LabInstanceProfile`.
*   **EventBridge Restrictions**: EventBridge rules to detect CodeCommit changes can be restricted. To circumvent this, the pipeline is configured with `PollForSourceChanges: true`, allowing CodePipeline to securely monitor changes directly.
*   **Pipeline Limit**: AWS Academy accounts are restricted to limited resources. Always clean up and delete the stack when not in use:
    ```bash
    aws cloudformation delete-stack --stack-name coffeecode-pipeline-stack
    ```
