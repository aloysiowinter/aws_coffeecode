# CoffeeCode AWS Deployment Project

This learning project demonstrates how to deploy a responsive static website for a fictional coffee shop called **CoffeeCode** onto an AWS EC2 instance. The infrastructure is defined using AWS CloudFormation, and the application files are deployed via AWS CodeDeploy.

---

## Table of Contents
1. [Project Overview](#project-overview)
2. [Project Structure](#project-structure)
3. [Architecture and Design](#architecture-and-design)
4. [Infrastructure Deployment (CloudFormation)](#infrastructure-deployment-cloudformation)
5. [Application Deployment (CodeDeploy)](#application-deployment-codedeploy)
6. [Deployment Lifecycle Scripts](#deployment-lifecycle-scripts)
7. [Testing and Verification](#testing-and-verification)
8. [Troubleshooting & Commands](#troubleshooting--commands)

---

## Project Overview

This project serves as a hands-on guide to understanding:
- **AWS CloudFormation**: Creating and managing an EC2 instance, security group, and IAM configuration.
- **AWS CodeDeploy**: Copying files and running lifecycle hooks on an EC2 instance.
- **Systems Manager (SSM)**: Securely accessing the instance command-line console (without exposing port 22/SSH).
- **Amazon Linux 2023 (AL2023)**: Running services on standard modern Linux AMIs.

---

## Project Structure

```text
aws-restaurant-site/
├── cloudformation/
│   └── template.yaml      # CloudFormation template for the EC2 instance & SGs
├── site/
│   ├── index.html         # HTML5 static CoffeeCode website
│   ├── styles.css         # Responsive CSS (warm coffee theme)
│   └── images/
│       └── hero.png       # Generated coffee shop hero banner
├── scripts/
│   ├── before_install.sh  # Hooks: Installs Apache and cleans web root
│   ├── after_install.sh   # Hooks: Restores correct file ownership/permissions
│   └── start_server.sh    # Hooks: Starts and restarts Apache HTTP server
├── appspec.yml            # CodeDeploy deployment specification file
└── README.md              # This documentation file
```

---

## Architecture and Design

### 1. Security First (No SSH Required)
This project is configured to run without opening Port 22 (SSH). Security groups are restricted to **Port 80 (HTTP)** inbound. Instead of SSH, we rely on **AWS Systems Manager (SSM) Session Manager** for all terminal access, which uses the instance profile credentials instead of cryptographic SSH keys.

### 2. Website Design
The site utilizes a premium coffee shop design called **CoffeeCode** with a developer theme:
- Built strictly with HTML5 and responsive vanilla CSS (no JS framework overhead).
- Uses a rich, warm coffee palette (deep espresso brown, cream backdrops, caramel accents).
- Contains programming puns on the menu items (e.g., *JavaScript Latte*, *Python Pour-Over*).

---

## Infrastructure Deployment (CloudFormation)

### 1. Template Validation
To verify the template syntax before creating the stack, run:
```bash
aws cloudformation validate-template --template-body file://cloudformation/template.yaml
```

### 2. Create the Stack
To deploy the EC2 instance and security group, run:
```bash
aws cloudformation create-stack \
  --stack-name coffeecode-site-stack \
  --template-body file://cloudformation/template.yaml
```
> [!NOTE]
> This template uses the default `LabInstanceProfile` parameter value, which is pre-created in AWS Academy Learner Labs. No custom IAM role creation is performed, making it compatible with restricted learner accounts out of the box.

### 3. Retrieve Outputs
Once the stack status is `CREATE_COMPLETE`, query the public URL and information:
```bash
aws cloudformation describe-stacks \
  --stack-name coffeecode-site-stack \
  --query "Stacks[0].Outputs"
```

### 4. Delete the Stack
To clean up and delete the resources to avoid incurring ongoing costs:
```bash
aws cloudformation delete-stack --stack-name coffeecode-site-stack
```

---

## Application Deployment (CodeDeploy)

CodeDeploy uses the `appspec.yml` file located at the root of the project to understand:
1. Which files to copy and where to copy them.
2. What shell scripts to run at different stages of the application lifecycle.

### `appspec.yml` Mapping:
```yaml
version: 0.0
os: linux
files:
  - source: /site
    destination: /var/www/html
```
- **source**: `/site` directs CodeDeploy to copy everything inside the `site` directory of the bundle.
- **destination**: `/var/www/html` is the directory where Apache looks for files to serve.

---

## Deployment Lifecycle Scripts

CodeDeploy runs scripts at specific moments in the application rollout.

### 1. `before_install.sh` (BeforeInstall hook)
- Checks if the Apache server (`httpd`) is installed. If not, it installs it via `dnf` (or falls back to `yum`).
- Deletes any leftover or legacy files from `/var/www/html` to prevent clutter.

### 2. `after_install.sh` (AfterInstall hook)
- Sets correct ownership of the website files (`apache:apache`).
- Adjusts directory permissions to `755` and file permissions to `644` so Apache can read and serve them.

### 3. `start_server.sh` (ApplicationStart hook)
- Enables the Apache service to start automatically on system boot.
- Restarts Apache to load the new website contents.

---

## Testing and Verification

### 1. Initial State (Placeholder)
Directly after CloudFormation finishes creating the instance (and before CodeDeploy runs), navigating to `http://<PublicDns>` or `http://<PublicIp>` will show the default placeholder page:
```text
Instance Successfully Provisioned!
CodeDeploy Status: Awaiting the initial application deployment hook.
```

### 2. Deployed State (CoffeeCode Site)
After zip-bundling your repository, pushing it to S3, and executing a CodeDeploy deployment, refresh your browser at `http://<PublicDns>` to see the full, polished CoffeeCode developer site.

---

## Troubleshooting & Commands

If you need to connect to the instance to investigate logs or issues, connect using **SSM Session Manager** via the AWS Console or using the AWS CLI:
```bash
aws ssm start-session --target <Instance-ID>
```

Once connected to the shell, you can use these useful commands:

### Check Web Server Status
```bash
# Check if Apache is running
sudo systemctl status httpd

# Restart Apache manually
sudo systemctl restart httpd

# View Apache access logs
tail -n 20 /var/log/httpd/access_log

# View Apache error logs
tail -n 20 /var/log/httpd/error_log
```

### Check CodeDeploy Agent Status
```bash
# Check if CodeDeploy Agent is running
sudo systemctl status codedeploy-agent

# Restart CodeDeploy Agent
sudo systemctl restart codedeploy-agent

# View CodeDeploy Agent log files (highly useful for checking script printouts)
tail -n 50 /var/log/aws/codedeploy-agent/codedeploy-agent.log
```

### Local Network Verification
```bash
# Verify local web server response
curl -I http://localhost
```

### UserData Initialization Logs
If the CodeDeploy agent fails to install altogether, inspect the script logs running on startup:
```bash
cat /var/log/user-data.log
```
