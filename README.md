# ECS Multi-Service Terraform Jenkins Pipeline

> **Production-grade Infrastructure as Code for deploying and managing multiple ECS Fargate microservices with automated CI/CD**

[![Terraform](https://img.shields.io/badge/Terraform-≥1.10-623CE4?logo=terraform)](https://www.terraform.io/)
[![AWS ECS](https://img.shields.io/badge/AWS-ECS_Fargate-FF9900?logo=amazon-aws)](https://aws.amazon.com/ecs/)
[![Jenkins](https://img.shields.io/badge/Jenkins-Pipeline-D24939?logo=jenkins)](https://www.jenkins.io/)

---

## 📋 Table of Contents

- [Overview](#-overview)
- [Architecture](#-architecture)
- [Prerequisites](#-prerequisites)
- [Quick Start](#-quick-start)
- [Configuration](#-configuration)
- [Deployment Pipeline](#-deployment-pipeline)
- [Infrastructure Modules](#-infrastructure-modules)
- [Operations](#-operations)
- [Development Workflow](#-development-workflow)
- [Troubleshooting](#-troubleshooting)
- [Security Considerations](#-security-considerations)
- [Cost Optimization](#-cost-optimization)

---

## 🎯 Overview

This repository provides a complete infrastructure-as-code solution for deploying and managing **11 containerized microservices** on AWS ECS Fargate. It combines Terraform's declarative infrastructure management with Jenkins' powerful CI/CD automation.

### Key Capabilities

- **Multi-Service Management**: Deploy 1-11 services simultaneously or selectively
- **Automated CI/CD**: End-to-end pipeline from source code to production
- **Security Scanning**: Integrated Trivy vulnerability scanning before deployment
- **Auto-Scaling**: SQS-based autoscaling for queue-driven workloads
- **Load Balancing**: Optional ALB integration with host-based routing
- **State Management**: S3-backed Terraform state with service-level isolation
- **Environment Isolation**: Separate staging and mainline environments

### Service Portfolio

The infrastructure manages 11 distinct ECS services:
- **Services 01-06**: Staging environment services
- **Services 07-11**: Mainline (production) environment services

Each service can be independently configured for:
- CPU/Memory allocation (512-16384 CPU units, 512+ MiB memory)
- Ephemeral storage (21-200 GiB)
- Autoscaling policies (SQS-based metrics)
- Load balancing (ALB with host header routing)
- Environment variable injection (S3-based env files)

---

## 🏗️ Architecture

### High-Level Design

```
┌─────────────────────────────────────────────────────────────────┐
│                         Jenkins Pipeline                         │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐       │
│  │  Checkout│→ │  Build   │→ │  Scan    │→ │  Push    │       │
│  │  Source  │  │  Docker  │  │  Trivy   │  │  ECR     │       │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘       │
│                                      ↓                           │
│             ┌──────────────────────────────────────┐            │
│             │  Terraform Apply (per service)       │            │
│             └──────────────────────────────────────┘            │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                        AWS Infrastructure                        │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │                    ECS Cluster                            │   │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐       │   │
│  │  │  Service 01 │  │  Service 02 │  │  Service ... │      │   │
│  │  │   (Fargate) │  │   (Fargate) │  │   (Fargate)  │      │   │
│  │  │   + ALB     │  │             │  │   + ALB      │      │   │
│  │  └─────────────┘  └─────────────┘  └─────────────┘       │   │
│  └──────────────────────────────────────────────────────────┘   │
│                              ↓                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │            Autoscaling (SQS-based)                        │   │
│  │  CloudWatch → SQS Depth Metric → Step Scaling Policies   │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  Supporting Resources                                     │   │
│  │  • VPC, Subnets, Security Groups                         │   │
│  │  • IAM Roles (Task, Execution)                           │   │
│  │  • ECR Repositories                                       │   │
│  │  • S3 Buckets (env files, Terraform state)              │   │
│  │  • CloudWatch Logs (30-day retention)                    │   │
│  │  • SQS Queues (FIFO & Standard)                          │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

### Design Decisions

#### 1. **Modular Terraform Architecture**
- **Root module** ([main.tf](main.tf)): Orchestrates service deployment
- **ecs-service module**: Reusable ECS service + task definition + logs
- **autoscaling module**: SQS-based autoscaling with CloudWatch alarms

**Rationale**: Enables code reuse, simplifies testing, and allows independent module versioning.

#### 2. **JSON-Driven Configuration**
- Single source of truth: [services-config.json](services-config.json)
- 493 lines defining all 11 services and global settings
- Parsed by Jenkins pipeline for dynamic deployment

**Rationale**: Declarative configuration reduces pipeline complexity and makes service changes a simple JSON edit.

#### 3. **Per-Service Terraform State**
- State key pattern: `ecs/services/non-production/{service-name}/terraform.tfstate`
- S3 backend with state locking (DynamoDB)

**Rationale**: Prevents state conflicts, enables parallel deployments, limits blast radius.

#### 4. **FARGATE_SPOT Capacity Provider**
- Default: 100% FARGATE_SPOT for cost savings (up to 70% cheaper)
- Fallback to FARGATE on interruption

**Rationale**: Non-production workloads can tolerate interruptions; significant cost reduction.

#### 5. **Security-First Pipeline**
- Trivy scanning blocks deployments with HIGH/CRITICAL vulnerabilities
- Configurable threshold: `MAX_CRITICAL_VULNS=0`, `MAX_HIGH_VULNS=5`

**Rationale**: Prevents deployment of vulnerable containers, meets compliance requirements.

---

## 🔧 Prerequisites

### Required Tools

| Tool | Version | Purpose | Installation |
|------|---------|---------|--------------|
| **Terraform** | ≥ 1.10.0 | Infrastructure provisioning | [Download](https://www.terraform.io/downloads) |
| **AWS CLI** | ≥ 2.x | AWS API interactions | [Install Guide](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) |
| **Docker** | ≥ 20.x | Container builds | [Get Docker](https://docs.docker.com/get-docker/) |
| **Python** | ≥ 3.8 | ECR image retrieval script | [Python.org](https://www.python.org/downloads/) |
| **Trivy** | ≥ 0.40 | Vulnerability scanning | [Install Trivy](https://aquasecurity.github.io/trivy/latest/getting-started/installation/) |
| **jq** | ≥ 1.6 | JSON processing (optional) | `apt-get install jq` / `brew install jq` |

### AWS Prerequisites

#### 1. **IAM Roles & Permissions**

Create the following IAM roles (or use existing ones):

```bash
# Task Execution Role (required for all services)
aws iam create-role \
  --role-name ecsTaskExecutionRole \
  --assume-role-policy-document file://trust-policy-ecs.json

aws iam attach-role-policy \
  --role-name ecsTaskExecutionRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

# Staging Task Role (for services 01-06)
aws iam create-role \
  --role-name staging-resources-access-role \
  --assume-role-policy-document file://trust-policy-ecs.json
# Attach policies: S3, SQS, DynamoDB, etc.

# Mainline Task Role (for services 07-11)
aws iam create-role \
  --role-name mainline-resources-access-role \
  --assume-role-policy-document file://trust-policy-ecs.json

# Jenkins ECR Role (for image pushes)
aws iam create-role \
  --role-name jenkins-ecr-role \
  --assume-role-policy-document file://trust-policy-jenkins.json

aws iam attach-role-policy \
  --role-name jenkins-ecr-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser
```

**Trust Policy Example** (`trust-policy-ecs.json`):
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"Service": "ecs-tasks.amazonaws.com"},
    "Action": "sts:AssumeRole"
  }]
}
```

#### 2. **ECS Cluster**

```bash
aws ecs create-cluster \
  --cluster-name ecs-cluster-name \
  --capacity-providers FARGATE FARGATE_SPOT \
  --default-capacity-provider-strategy \
    capacityProvider=FARGATE_SPOT,weight=1
```

#### 3. **VPC & Networking**

Ensure you have:
- **VPC** with DNS resolution enabled
- **Private subnets** with NAT Gateway or PrivateLink for ECR/S3
- **Security groups** allowing:
  - Outbound HTTPS (443) for ECR, S3, CloudWatch
  - Inbound from ALB (if using load balancer)
  - Appropriate service-to-service communication

#### 4. **S3 Buckets**

```bash
# Terraform state bucket
aws s3 mb s3://terraform-state-bucket --region us-west-2

# Enable versioning (recommended)
aws s3api put-bucket-versioning \
  --bucket terraform-state-bucket \
  --versioning-configuration Status=Enabled

# Environment files bucket
aws s3 mb s3://S3-BUCKET-NAME --region us-west-2
```

#### 5. **ECR Repositories**

Create ECR repositories for each service:

```bash
for i in {01..11}; do
  aws ecr create-repository \
    --repository-name ecs-service-name-$i \
    --region us-west-2
done
```

#### 6. **SQS Queues** (for autoscaling-enabled services)

```bash
# Example for service 01 (FIFO queue)
aws sqs create-queue \
  --queue-name SQS-QUEUE-NAME-01.fifo \
  --attributes FifoQueue=true,ContentBasedDeduplication=true
```

#### 7. **Application Load Balancer** (for services with ALB)

If using ALB for service 02:
```bash
# Create ALB, listener, and note the ARNs
# Update services-config.json with:
# - listenerArn
# - vpcId
# - hostHeader (e.g., service-02.example.com)
```

### Jenkins Prerequisites

#### 1. **Jenkins Plugins**

Install via Jenkins UI (`Manage Jenkins` → `Manage Plugins`):

- **Pipeline** (Workflow Aggregator)
- **Git Plugin**
- **AWS Credentials Plugin**
- **Extended Choice Parameter Plugin**
- **Workspace Cleanup Plugin**
- **Credentials Binding Plugin**

#### 2. **Jenkins Credentials**

Add the following credentials to Jenkins:

| Credential ID | Type | Purpose | How to Add |
|---------------|------|---------|------------|
| `jenkins-automation-user` | AWS Credentials | Terraform AWS operations | Use AWS Access Key + Secret |
| `git-credential-id` | SSH Username with private key | Clone Git repositories | Add your SSH private key |

**Path**: `Jenkins` → `Manage Jenkins` → `Credentials` → `System` → `Global credentials`

#### 3. **Jenkins Agent Requirements**

The build agent must have:
- Docker daemon running
- Trivy installed
- AWS CLI configured
- Terraform binary in PATH
- Python 3.8+ with boto3 (`pip install boto3`)

---

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone git@github.com:github-org/application-repo.git
cd application-repo
```

### 2. Configure Your Services

Edit [services-config.json](services-config.json) to match your AWS environment:

```json
{
  "global": {
    "aws": {
      "accountId": "123456789012",  // ← Replace with your AWS account ID
      "region": "us-west-2"
    },
    "ecs": {
      "cluster": "my-ecs-cluster",  // ← Your ECS cluster name
      // ... update role ARNs
    },
    "terraform": {
      "stateBucket": "my-terraform-state-bucket"  // ← Your S3 bucket
    },
    "credentials": {
      "terraform": "my-jenkins-aws-creds",  // ← Your Jenkins credential ID
      "git": "my-git-ssh-key"
    }
  },
  "services": {
    "ecs-service-name-01": {
      // Configure each service...
    }
  }
}
```

**Key fields to update**:
- `aws.accountId`: Your AWS account ID
- `ecs.cluster`, `ecs.*TaskRoleArn`: Your ECS cluster and IAM role ARNs
- `terraform.stateBucket`: Your S3 bucket for Terraform state
- `credentials.terraform`, `credentials.git`: Your Jenkins credential IDs
- `network.securityGroup`, `network.subnet`: Your VPC networking IDs

### 3. Validate AWS Resources

Run the validation script to ensure all prerequisites exist:

```bash
# Edit check-resources.sh to set your AWS profile
export AWS_PROFILE=your-aws-profile

bash check-resources.sh
```

Expected output:
```
✓ ECS Cluster: ecs-cluster-name (ACTIVE)
✓ IAM Roles: staging-resources-access-role, mainline-resources-access-role
✓ VPC: vpc-xxxxx
✓ Subnets: subnet-xxxxx, subnet-yyyyy
✓ Security Groups: sg-xxxxx
✓ SQS Queues: 10 queues found
✓ S3 Buckets: terraform-state-bucket, S3-BUCKET-NAME
✓ ECR Repositories: 11 repositories
```

### 4. Initialize Terraform (Local Testing)

For a single service:

```bash
cd terraform/services

# Initialize with backend configuration
terraform init \
  -backend-config="bucket=terraform-state-bucket" \
  -backend-config="key=ecs/services/non-production/ecs-service-name-01/terraform.tfstate" \
  -backend-config="region=us-west-2"

# Create a tfvars file (or use Jenkins-generated one)
cat > ecs-service-name-01.tfvars <<EOF
ecs_service_name = "ecs-service-name-01"
ecs_cluster_name = "ecs-cluster-name"
ecs_cluster_id   = "arn:aws:ecs:us-west-2:123456789012:cluster/ecs-cluster-name"
image_uri        = "123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:latest"
env              = "stg"
region           = "us-west-2"
cpuSize          = 512
memorySize       = 2048
# ... see variables.tf for all options
EOF

# Plan
terraform plan -var-file=ecs-service-name-01.tfvars

# Apply
terraform apply -var-file=ecs-service-name-01.tfvars -auto-approve
```

### 5. Set Up Jenkins Pipeline

#### Option A: Create Pipeline via UI

1. Navigate to Jenkins → New Item
2. Enter name: `ECS-Multi-Service-Deploy`
3. Select **Pipeline**, click OK
4. Under **Pipeline** section:
   - Definition: **Pipeline script from SCM**
   - SCM: **Git**
   - Repository URL: `git@github.com:github-org/application-repo.git`
   - Script Path: `services.gvy`
5. Save

#### Option B: Jenkinsfile (if using multibranch pipeline)

Create `Jenkinsfile` at repository root:
```groovy
@Library('shared-library') _  // Optional
load 'services.gvy'
```

### 6. Run Your First Deployment

1. Open the Jenkins job
2. Click **Build with Parameters**
3. Select target services (e.g., `ecs-service-name-01`)
4. Set branch: `master` (or your feature branch)
5. Enable **AUTO_APPROVE** (use caution in production)
6. Click **Build**

Monitor the console output for:
- ✅ Source checkout
- ✅ Docker build
- ✅ Trivy scan (0 CRITICAL vulnerabilities)
- ✅ ECR push
- ✅ Terraform apply
- ✅ Deployment complete

---

## ⚙️ Configuration

### services-config.json Structure

The configuration file has two main sections:

#### Global Configuration

```json
{
  "global": {
    "aws": {
      "accountId": "AWS-ACCOUNT-ID",       // AWS account where resources reside
      "region": "us-west-2"                 // Primary deployment region
    },
    "ecs": {
      "cluster": "ecs-cluster-name",       // ECS cluster name
      "stgTaskRoleArn": "arn:...",          // IAM role for staging services
      "mainlineTaskRoleArn": "arn:...",     // IAM role for mainline services
      "rcUriExtractorRole": "arn:..."       // IAM role for Jenkins to query ECS
    },
    "terraform": {
      "basePath": "terraform/services",     // Relative path to Terraform root
      "stateBucket": "terraform-state-bucket",  // S3 bucket for state files
      "stateKeyPrefix": "ecs/services/non-production"  // State key prefix
    },
    "credentials": {
      "terraform": "jenkins-automation-user",  // Jenkins AWS credential ID
      "git": "git-credential-id"                // Jenkins Git credential ID
    },
    "build": {
      "ecrRepo": "AWS-ACCOUNT-ID.dkr.ecr.us-west-2.amazonaws.com"  // ECR registry
    },
    "tags": {
      "company": "Company-A",    // Applied to all resources
      "owner": "User-1",
      "system": "Project-X"
    }
  }
}
```

#### Service Configuration

Each service entry follows this schema:

```json
{
  "services": {
    "ecs-service-name-01": {
      "_comment": "Human-readable description",
      "rcServiceName": "ecs-service-name-01",  // Must match key for image retrieval
      
      "ecs": {
        "envFile": "arn:aws:s3:::bucket/path/to/file.env",  // S3 ARN of env file
        "useEnvFile": true                      // Whether to inject env file
      },
      
      "resources": {
        "cpu": "512",                           // 256|512|1024|2048|4096|8192|16384
        "memory": "2048"                        // MiB, must be compatible with CPU
      },
      
      "ephemeralStorage": {
        "enabled": false,                       // Enable custom ephemeral storage
        "sizeInGiB": 21                         // 21-200 GiB
      },
      
      "features": {
        "enableLoadBalancer": false,            // Enable ALB integration
        "enableSqsAutoscaling": true            // Enable SQS-based autoscaling
      },
      
      "autoscaling": {
        "minInstances": 1,                      // Minimum task count
        "maxInstances": 5,                      // Maximum task count
        "thresholdMessages": 100,               // SQS messages to trigger scale-out
        "sqsName": "SQS-QUEUE-NAME-01.fifo"    // SQS queue to monitor
      },
      
      "network": {
        "securityGroup": "SECURITY-GROUP-ID",   // Security group ID
        "subnet": "SUBNET-ID"                   // Comma-separated subnet IDs
      },
      
      "tags": {
        "environment": "stg",                   // stg | mainline
        "costApp": "CostApp-STG"               // Cost allocation tag
      },
      
      "build": {
        "gitRepo": "git@github.com:github-org/application-repo.git",
        "sourceSubdirectory": "ServiceDirectory01",  // Path within repo
        "dockerfilePath": "Dockerfile",              // Relative to sourceSubdirectory
        "branch": "master"                           // Git branch to build
      }
    }
  }
}
```

#### ALB-Enabled Service Example

```json
{
  "services": {
    "ecs-service-name-02": {
      "features": {
        "enableLoadBalancer": true,
        "enableSqsAutoscaling": false
      },
      "alb": {
        "listenerArn": "arn:aws:elasticloadbalancing:us-west-2:ACCOUNT:listener/app/ALB-NAME/...",
        "vpcId": "VPC-ID",
        "hostHeader": "service-02.example.com",
        "containerPort": 8080,
        "targetPort": 8080,
        "protocol": "HTTP",
        "healthCheck": {
          "path": "/health",
          "interval": 30,
          "timeout": 5,
          "healthyThreshold": 2,
          "unhealthyThreshold": 3,
          "matcher": "200"
        }
      }
    }
  }
}
```

### Terraform Variables Reference

See [variables.tf](variables.tf) for all available variables. Key variables:

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `ecs_service_name` | string | - | **Required**. ECS service name (1-255 chars) |
| `ecs_cluster_id` | string | - | **Required**. ECS cluster ARN |
| `image_uri` | string | - | **Required**. Docker image URI from ECR |
| `env` | string | - | **Required**. Environment: `stg` or `mainline` |
| `cpuSize` | number | 1024 | CPU units (256-16384) |
| `memorySize` | number | 2048 | Memory in MiB (≥512) |
| `enable_autoscaling` | bool | false | Enable autoscaling module |
| `enable_load_balancer` | bool | false | Enable ALB integration |
| `use_env_file` | bool | false | Load env vars from S3 |
| `log_retention_days` | number | 30 | CloudWatch log retention |
| `enable_execute_command` | bool | true | Enable ECS Exec for debugging |
| `deployment_circuit_breaker` | bool | true | Enable deployment rollback on failure |

**CPU/Memory Compatibility Matrix**:

| CPU (units) | Memory (MiB) Options |
|-------------|----------------------|
| 256 | 512, 1024, 2048 |
| 512 | 1024, 2048, 3072, 4096 |
| 1024 | 2048, 3072, 4096, 5120, 6144, 7168, 8192 |
| 2048 | 4096-16384 (1024 increments) |
| 4096 | 8192-30720 (1024 increments) |
| 8192 | 16384-61440 (4096 increments) |
| 16384 | 32768-122880 (8192 increments) |

---

## 🔄 Deployment Pipeline

### Pipeline Stages

The Jenkins pipeline ([services.gvy](services.gvy)) executes 8 stages per service:

#### Stage 1: Load Configuration
- Reads [services-config.json](services-config.json)
- Validates selected services exist
- Extracts global and service-specific configurations
- Converts complex JSON objects to simple strings (avoids serialization issues)

#### Stage 2: Checkout Source Code
- Clones Git repository for each service
- Uses configured branch (default: `master`)
- Isolates each service in `sourceCode-{service-name}/` directory

#### Stage 3: Build Docker Image
- Builds image from configured Dockerfile
- Tags with pattern: `{BUILD_NUMBER}-{ENVIRONMENT}-{TIMESTAMP}`
  - Example: `123-STG-2026-FEB-12-14-30-45`
- Uses source subdirectory if specified

#### Stage 4: Trivy Security Scan
- Scans for CRITICAL, HIGH, MEDIUM vulnerabilities
- Configurable thresholds:
  ```groovy
  MAX_CRITICAL_VULNS = 0   // Zero tolerance for CRITICAL
  MAX_HIGH_VULNS = 5       // Allow up to 5 HIGH
  MAX_MEDIUM_VULNS = 50    // Allow up to 50 MEDIUM
  ```
- **Behavior**:
  - **CRITICAL** exceeds threshold → **Abort deployment**
  - **HIGH** exceeds threshold → **Prompt user** (proceed/abort)
  - **MEDIUM** exceeds threshold → **Warning only**
- Generates JSON report for audit trail

#### Stage 5: Push to ECR
- Assumes IAM role (`jenkins-ecr-role`) for ECR access
- Logs in to ECR registry
- Tags image: `{ECR_REPO}/{SERVICE_NAME}:{TAG}`
- Pushes to ECR
- Cleans up local images to save disk space

#### Stage 6: Get Current Image (Deployment Check)
- Queries running ECS service for current image URI
- Uses Python script ([get-image-uri-rc.py](get-image-uri-rc.py))
- **Compares** new image vs. current image
- **Skips Terraform** if images match (no-op deployment)

#### Stage 7: Terraform Apply
- Generates `.tfvars` file with service configuration
- Runs `terraform init` with S3 backend
- Runs `terraform plan` → saves plan file
- **If AUTO_APPROVE=true**: Runs `terraform apply -auto-approve`
- **If AUTO_APPROVE=false**: Waits for manual approval
- Timeout: 10 minutes
- **Circuit Breaker**: ECS automatically rolls back failed deployments

#### Stage 8: Deployment Summary
- Categorizes services:
  - ✅ **Deployed**: Successfully applied
  - ⏭️ **Skipped**: No changes (image URI match)
  - ⛔ **Aborted**: Security scan failure or user decision
  - ❌ **Failed**: Terraform errors
- Displays metrics (build time, image size)

### Pipeline Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `TARGET_FUNCTION` | Multi-select | All services | Services to deploy (checkboxes) |
| `branch` | String | `master` | Git branch to build from |
| `AUTO_APPROVE` | Boolean | `true` | Skip Terraform approval prompt |

### Pipeline Execution Flow

```mermaid
graph TD
    A[Load Config] --> B[Checkout Source]
    B --> C[Build Docker Image]
    C --> D{Trivy Scan}
    D -->|CRITICAL > 0| E[Abort]
    D -->|HIGH > 5| F{User Decision}
    F -->|Abort| E
    F -->|Proceed| G[Push to ECR]
    D -->|Pass| G
    G --> H[Get Current Image]
    H --> I{Image Changed?}
    I -->|No| J[Skip Terraform]
    I -->|Yes| K[Terraform Plan]
    K --> L{AUTO_APPROVE?}
    L -->|Yes| M[Apply Immediately]
    L -->|No| N[Wait for Approval]
    N --> M
    M --> O[Deployment Complete]
    J --> O
```

### State Management Strategy

Each service has **isolated Terraform state**:

```
s3://terraform-state-bucket/
  └── ecs/services/non-production/
      ├── ecs-service-name-01/
      │   └── terraform.tfstate
      ├── ecs-service-name-02/
      │   └── terraform.tfstate
      └── ...
```

**Benefits**:
- ✅ Parallel deployments (no state locking conflicts)
- ✅ Limited blast radius (one service failure doesn't affect others)
- ✅ Granular versioning (revert individual services)
- ✅ Clear ownership (state per service)

**Trade-offs**:
- ⚠️ No cross-service resource sharing via data sources
- ⚠️ Must manage shared resources (VPC, IAM roles) separately

---

## 🧩 Infrastructure Modules

### ECS Service Module

**Location**: [modules/ecs-service/](modules/ecs-service/)

**Purpose**: Creates a complete ECS Fargate service with CloudWatch logging.

**Resources Created**:
- `aws_ecs_service`: ECS service with desired count, networking, capacity providers
- `aws_ecs_task_definition`: Task definition with container, resources, env files
- `aws_cloudwatch_log_group`: Log group with configurable retention
- `aws_alb_target_group`: (Optional) ALB target group for load balancing
- `aws_lb_listener_rule`: (Optional) Host-based routing rule

**Key Features**:
- **Capacity Providers**: Defaults to FARGATE_SPOT for cost optimization
- **ECS Exec**: Enabled by default (`enable_execute_command = true`)
- **Deployment Circuit Breaker**: Auto-rollback on failure
- **Lifecycle Rules**: `ignore_changes = [desired_count]` prevents autoscaling conflicts
- **S3 Environment Files**: Inject secrets/configs from S3 without rebuilding images

**Example Usage**:
```hcl
module "ecs_service" {
  source = "./modules/ecs-service"

  service_name       = "my-api"
  cluster_id         = "arn:aws:ecs:us-west-2:123456789012:cluster/my-cluster"
  cpu                = 1024
  memory             = 2048
  image_uri          = "123456789012.dkr.ecr.us-west-2.amazonaws.com/my-api:v1.0"
  region             = "us-west-2"
  task_role_arn      = "arn:aws:iam::123456789012:role/my-task-role"
  execution_role_arn = "arn:aws:iam::123456789012:role/ecsTaskExecutionRole"

  use_env_file       = true
  env_file           = "arn:aws:s3:::my-bucket/my-api.env"

  security_group_ids = ["sg-xxxxx"]
  subnet_ids         = ["subnet-xxxxx", "subnet-yyyyy"]

  enable_load_balancer = true
  alb_listener_arn     = "arn:aws:elasticloadbalancing:..."
  alb_vpc_id           = "vpc-xxxxx"
  alb_host_header      = "api.example.com"
  alb_container_port   = 8080

  tags = {
    Environment = "production"
    Team        = "platform"
  }
}
```

**Outputs**:
- `service_id`, `service_arn`: ECS service identifiers
- `task_definition_arn`: Full ARN with revision
- `log_group_name`: CloudWatch log group for querying

**See**: [modules/ecs-service/README.md](modules/ecs-service/README.md)

---

### Autoscaling Module

**Location**: [modules/autoscaling/](modules/autoscaling/)

**Purpose**: Configures SQS-based autoscaling with CloudWatch alarms.

**Resources Created**:
- `aws_appautoscaling_target`: Defines min/max capacity
- `aws_appautoscaling_policy` (scale-out): Adds tasks when queue depth increases
- `aws_appautoscaling_policy` (scale-in): Removes tasks when queue depth decreases
- `aws_cloudwatch_metric_alarm` (scale-out): Monitors SQS `ApproximateNumberOfMessagesVisible`
- `aws_cloudwatch_metric_alarm` (scale-in): Monitors same metric for scale-down

**Key Features**:
- **Step Scaling**: Incremental adjustments (default: +1/-1 tasks)
- **Cooldown Periods**: 5-minute default to prevent flapping
- **SQS Metrics**: Queue depth (FIFO or standard queues)
- **Configurable Thresholds**: Separate scale-out/scale-in thresholds

**Scaling Logic**:
```
Queue Depth > 100 messages → Add 1 task
Queue Depth < 10 messages  → Remove 1 task
```

**Example Usage**:
```hcl
module "autoscaling" {
  source = "./modules/autoscaling"

  service_name = "my-worker"
  cluster_name = "my-cluster"
  min_capacity = 1
  max_capacity = 10

  enable_sqs_scaling = true
  scale_out_threshold = 100  # Messages in queue
  scale_in_threshold  = 10

  alarm_dimensions = {
    QueueName = "my-processing-queue.fifo"
  }

  tags = {
    Environment = "production"
  }
}
```

**Advanced Configuration**:
```hcl
# Custom step adjustments
scale_out_step_adjustments = [
  { metric_interval_lower_bound = 0, metric_interval_upper_bound = null, scaling_adjustment = 2 }
]

# Longer cooldown for bursty workloads
scale_out_cooldown = 600  # 10 minutes
```

**Outputs**:
- `autoscaling_target_id`: Resource ID for other policies
- `scale_out_policy_arn`, `scale_in_policy_arn`: Policy ARNs
- `scale_out_alarm_id`, `scale_in_alarm_id`: CloudWatch alarm IDs

**Best Practices**:
1. **Set conservative thresholds**: Avoid over-scaling on temporary spikes
2. **Monitor alarm state**: Use CloudWatch dashboards to validate behavior
3. **Test with load**: Simulate queue depth increases to verify scaling
4. **Adjust cooldowns**: Match to your service startup time

**See**: [modules/autoscaling/README.md](modules/autoscaling/README.md)

---

## 🛠️ Operations

### Deploying a Single Service

**Via Jenkins**:
1. Build with Parameters → Select one service → Build
2. Monitor console output for success

**Via Terraform CLI** (for testing):
```bash
cd terraform/services

# Generate tfvars (or copy from Jenkins build)
cat > my-service.tfvars <<EOF
ecs_service_name = "ecs-service-name-01"
image_uri        = "123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:123-STG-2026-FEB-12"
# ... (see Quick Start for full example)
EOF

# Initialize and apply
terraform init \
  -backend-config="bucket=terraform-state-bucket" \
  -backend-config="key=ecs/services/non-production/ecs-service-name-01/terraform.tfstate" \
  -backend-config="region=us-west-2"

terraform apply -var-file=my-service.tfvars
```

### Deploying Multiple Services

**Batch Deployment**:
1. Build with Parameters
2. Check all desired services (Shift+Click for range selection)
3. Build

**Parallel Execution**: Jenkins processes services sequentially to avoid resource contention, but each service has isolated state.

**Partial Failure Handling**: If one service fails, others continue deploying. Final summary shows:
- ✅ Deployed: Services successfully applied
- ❌ Failed: Services with errors (check logs)

### Rolling Back a Deployment

#### Option 1: Rollback via Jenkins (Re-deploy Previous Image)

```bash
# Find previous image tag
aws ecs describe-services \
  --cluster ecs-cluster-name \
  --services ecs-service-name-01 \
  --query 'services[0].taskDefinition' \
  --output text

aws ecs describe-task-definition \
  --task-definition ecs-service-name-01:42 \
  --query 'taskDefinition.containerDefinitions[0].image'
# Output: 123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:122-STG-2026-FEB-11

# Manually edit services-config.json or create a rollback tfvars:
cat > rollback.tfvars <<EOF
image_uri = "123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:122-STG-2026-FEB-11"
# ... other vars
EOF

terraform apply -var-file=rollback.tfvars
```

#### Option 2: Terraform State Rollback (Advanced)

```bash
# List state versions
aws s3api list-object-versions \
  --bucket terraform-state-bucket \
  --prefix ecs/services/non-production/ecs-service-name-01/

# Download previous version
aws s3api get-object \
  --bucket terraform-state-bucket \
  --key ecs/services/non-production/ecs-service-name-01/terraform.tfstate \
  --version-id {VERSION_ID} \
  previous-state.tfstate

# Restore (DANGEROUS - test thoroughly)
aws s3 cp previous-state.tfstate \
  s3://terraform-state-bucket/ecs/services/non-production/ecs-service-name-01/terraform.tfstate
```

⚠️ **Warning**: State rollback can cause Terraform drift. Prefer re-deploying previous image.

### Scaling Services Manually

**Temporary Scale Adjustment** (bypasses autoscaling):
```bash
aws ecs update-service \
  --cluster ecs-cluster-name \
  --service ecs-service-name-01 \
  --desired-count 5
```

**Permanent Scale Adjustment** (modify autoscaling limits):
1. Edit [services-config.json](services-config.json):
   ```json
   "autoscaling": {
     "minInstances": 2,  // ← Change from 1
     "maxInstances": 10
   }
   ```
2. Re-deploy via Jenkins (Terraform will update autoscaling target)

### Viewing Logs

**CloudWatch Logs**:
```bash
# View logs for a service
aws logs tail /ecs/ecs-service-name-01 --follow

# Filter for errors
aws logs filter-log-events \
  --log-group-name /ecs/ecs-service-name-01 \
  --filter-pattern "ERROR"

# Export logs
aws logs create-export-task \
  --log-group-name /ecs/ecs-service-name-01 \
  --from $(date -d '1 hour ago' +%s)000 \
  --to $(date +%s)000 \
  --destination s3-bucket-name \
  --destination-prefix ecs-logs/
```

**ECS Exec (Interactive Shell)**:
```bash
# List running tasks
aws ecs list-tasks \
  --cluster ecs-cluster-name \
  --service-name ecs-service-name-01

# Connect to task
aws ecs execute-command \
  --cluster ecs-cluster-name \
  --task arn:aws:ecs:us-west-2:123456789012:task/ecs-cluster-name/abc123... \
  --container ecs-service-name-01 \
  --interactive \
  --command "/bin/sh"
```

### Monitoring Service Health

**ECS Service Status**:
```bash
aws ecs describe-services \
  --cluster ecs-cluster-name \
  --services ecs-service-name-01 \
  --query 'services[0].[serviceName,status,runningCount,desiredCount,deployments[0].status]' \
  --output table
```

**CloudWatch Metrics**:
- **CPU/Memory Utilization**: `/aws/ecs/containerinsights/{cluster}/service/{service}`
- **Task Count**: `AWS/ECS` → `DesiredTaskCount`, `RunningTaskCount`
- **ALB Metrics** (if enabled): `AWS/ApplicationELB` → `TargetResponseTime`, `HTTPCode_Target_5XX_Count`

**Example CloudWatch Dashboard**:
```json
{
  "widgets": [
    {
      "type": "metric",
      "properties": {
        "metrics": [
          ["AWS/ECS", "CPUUtilization", {"stat": "Average"}],
          [".", "MemoryUtilization", {"stat": "Average"}]
        ],
        "period": 300,
        "region": "us-west-2",
        "title": "ECS Service Metrics"
      }
    }
  ]
}
```

### Infrastructure Drift Detection

**Terraform Drift Check**:
```bash
# Run plan to detect drift (no changes applied)
terraform plan -var-file=ecs-service-name-01.tfvars -detailed-exitcode

# Exit codes:
# 0 = no drift
# 1 = error
# 2 = drift detected
```

**Schedule Regular Checks**:
```groovy
// Jenkins cron trigger for weekly drift checks
triggers {
    cron('H 2 * * 0')  // Sunday 2 AM
}
```

---

## 💻 Development Workflow

### Adding a New Service

#### Step 1: Update Configuration

Edit [services-config.json](services-config.json):

```json
{
  "services": {
    "ecs-service-name-12": {
      "_comment": "New customer notification service",
      "rcServiceName": "ecs-service-name-12",
      "ecs": {
        "envFile": "arn:aws:s3:::S3-BUCKET-NAME/path/to/ecs-service-name-12.env",
        "useEnvFile": true
      },
      "resources": {
        "cpu": "512",
        "memory": "1024"
      },
      "ephemeralStorage": {
        "enabled": false,
        "sizeInGiB": 21
      },
      "features": {
        "enableLoadBalancer": false,
        "enableSqsAutoscaling": true
      },
      "autoscaling": {
        "minInstances": 1,
        "maxInstances": 3,
        "thresholdMessages": 50,
        "sqsName": "SQS-QUEUE-NAME-12.fifo"
      },
      "network": {
        "securityGroup": "SECURITY-GROUP-ID",
        "subnet": "SUBNET-ID"
      },
      "tags": {
        "environment": "stg",
        "costApp": "CostApp-STG"
      },
      "build": {
        "gitRepo": "git@github.com:github-org/application-repo.git",
        "sourceSubdirectory": "ServiceDirectory12",
        "dockerfilePath": "Dockerfile",
        "branch": "master"
      }
    }
  }
}
```

#### Step 2: Create AWS Resources

```bash
# Create ECR repository
aws ecr create-repository \
  --repository-name ecs-service-name-12 \
  --region us-west-2

# Create SQS queue
aws sqs create-queue \
  --queue-name SQS-QUEUE-NAME-12.fifo \
  --attributes FifoQueue=true,ContentBasedDeduplication=true

# Upload environment file
aws s3 cp ecs-service-name-12.env \
  s3://S3-BUCKET-NAME/path/to/ecs-service-name-12.env
```

#### Step 3: Update Jenkins Parameter

Edit [services.gvy](services.gvy) line 15:

```groovy
extendedChoice(
    name: 'TARGET_FUNCTION',
    value: 'ecs-service-name-01,...,ecs-service-name-11,ecs-service-name-12',  // Add new service
    visibleItemCount: 12  // Increment count
)
```

#### Step 4: Deploy

1. Commit changes to Git
2. Run Jenkins job
3. Select `ecs-service-name-12`
4. Build

### Modifying an Existing Service

#### Scenario 1: Increase CPU/Memory

Edit [services-config.json](services-config.json):

```json
"resources": {
  "cpu": "1024",    // Changed from 512
  "memory": "4096"  // Changed from 2048
}
```

Re-deploy via Jenkins. Terraform will:
1. Update task definition with new resources
2. Create new task definition revision
3. Update service to use new revision
4. ECS performs rolling update (zero downtime)

#### Scenario 2: Enable ALB

1. Create ALB resources (one-time):
   ```bash
   aws elbv2 create-load-balancer --name my-alb --subnets subnet-xxxxx subnet-yyyyy
   aws elbv2 create-listener --load-balancer-arn arn:... --protocol HTTP --port 80
   ```

2. Update [services-config.json](services-config.json):
   ```json
   "features": {
     "enableLoadBalancer": true,  // Changed from false
     "enableSqsAutoscaling": true
   },
   "alb": {
     "listenerArn": "arn:aws:elasticloadbalancing:us-west-2:...",
     "vpcId": "vpc-xxxxx",
     "hostHeader": "my-service.example.com",
     "containerPort": 8080,
     "targetPort": 8080,
     "protocol": "HTTP",
     "healthCheck": {
       "path": "/health",
       "interval": 30,
       "timeout": 5,
       "healthyThreshold": 2,
       "unhealthy Threshold": 3,
       "matcher": "200"
     }
   }
   ```

3. Re-deploy. Terraform will:
   - Create ALB target group
   - Create listener rule (host header routing)
   - Update service to register with target group

#### Scenario 3: Change Autoscaling Thresholds

Edit [services-config.json](services-config.json):

```json
"autoscaling": {
  "minInstances": 2,           // Increased from 1
  "maxInstances": 20,          // Increased from 5
  "thresholdMessages": 200,    // Increased from 100
  "sqsName": "SQS-QUEUE-NAME-01.fifo"
}
```

Re-deploy. Terraform will update:
- Autoscaling target min/max capacity
- CloudWatch alarm thresholds

### Testing Changes Locally

#### Option 1: Docker Build Test

```bash
cd ServiceDirectory01

# Build image
docker build -t ecs-service-name-01:test .

# Run locally
docker run -p 8080:8080 \
  -e ENV_VAR_1=value1 \
  ecs-service-name-01:test

# Test endpoint
curl http://localhost:8080/health
```

#### Option 2: Terraform Plan (Dry Run)

```bash
cd terraform/services

# Generate tfvars with test values
cat > test.tfvars <<EOF
ecs_service_name = "ecs-service-name-01"
image_uri        = "123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:test"
ecs_cluster_id   = "arn:aws:ecs:us-west-2:123456789012:cluster/ecs-cluster-name"
env              = "stg"
region           = "us-west-2"
cpuSize          = 512
memorySize       = 2048
# ... (see variables.tf for required vars)
EOF

# Initialize
terraform init \
  -backend-config="bucket=terraform-state-bucket" \
  -backend-config="key=ecs/services/non-production/test/terraform.tfstate" \
  -backend-config="region=us-west-2"

# Plan (no apply)
terraform plan -var-file=test.tfvars
```

#### Option 3: Trivy Local Scan

```bash
# Build image
docker build -t my-service:test .

# Scan for vulnerabilities
trivy image --severity CRITICAL,HIGH my-service:test

# Generate report
trivy image --format json --output report.json my-service:test
```

### Code Review Checklist

Before merging changes:

- [ ] **services-config.json**: All required fields present, valid JSON syntax
- [ ] **Resource Limits**: CPU/memory combination valid per AWS Fargate specs
- [ ] **Networking**: Security groups allow required traffic (ECS → ALB, ECS → SQS)
- [ ] **IAM Roles**: Task role has permissions for S3, SQS, DynamoDB, etc.
- [ ] **Environment Files**: Uploaded to S3 with correct ARN in config
- [ ] **ECR Repository**: Exists for new services
- [ ] **SQS Queue**: Created for autoscaling-enabled services
- [ ] **ALB Resources**: Listener, VPC ID correct for ALB-enabled services
- [ ] **Tags**: Cost allocation tags present (`costApp`, `environment`)
- [ ] **Terraform Validation**: `terraform validate` passes
- [ ] **Trivy Scan**: No CRITICAL vulnerabilities in base image

---

## 🔍 Troubleshooting

### Common Issues

#### Issue 1: Terraform State Lock

**Symptom**:
```
Error acquiring the state lock: ConditionalCheckFailedException
Lock Info:
  ID:        abc123-def456-...
  Path:      terraform-state-bucket/...
  Operation: OperationTypeApply
```

**Cause**: Previous Terraform run didn't release lock (crash, timeout).

**Solution**:
```bash
# Option 1: Force unlock (use with caution)
terraform force-unlock abc123-def456-...

# Option 2: Wait for automatic timeout (usually 20 minutes)

# Option 3: Manually delete lock in DynamoDB (if using locking table)
aws dynamodb delete-item \
  --table-name terraform-state-lock \
  --key '{"LockID":{"S":"terraform-state-bucket/ecs/services/non-production/ecs-service-name-01/terraform.tfstate-md5"}}'
```

#### Issue 2: ECR Authentication Failure

**Symptom**:
```
Error response from daemon: Get https://123456789012.dkr.ecr.us-west-2.amazonaws.com: no basic auth credentials
```

**Cause**: Docker not authenticated to ECR.

**Solution**:
```bash
# Re-authenticate
aws ecr get-login-password --region us-west-2 | \
  docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-west-2.amazonaws.com

# Verify credentials
docker pull 123456789012.dkr.ecr.us-west-2.amazonaws.com/ecs-service-name-01:latest
```

#### Issue 3: ECS Task Failing to Start

**Symptom**: Tasks enter `PENDING` state, then `STOPPED` immediately.

**Debugging Steps**:
```bash
# Check stopped task reason
aws ecs describe-tasks \
  --cluster ecs-cluster-name \
  --tasks arn:aws:ecs:us-west-2:123456789012:task/ecs-cluster-name/abc123... \
  --query 'tasks[0].stopCode'

# Common stop reasons:
# - "CannotPullContainerError": ECR permissions issue
# - "ResourceInitializationError": IAM execution role issue
# - "Essential container exited": Application crash

# Check CloudWatch logs
aws logs tail /ecs/ecs-service-name-01 --since 10m
```

**Common Fixes**:
```bash
# Fix 1: Execution role missing ECR permissions
aws iam attach-role-policy \
  --role-name ecsTaskExecutionRole \
  --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

# Fix 2: Task role missing S3 permissions (for env files)
aws iam attach-role-policy \
  --role-name staging-resources-access-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess

# Fix 3: Image doesn't exist
aws ecr describe-images \
  --repository-name ecs-service-name-01 \
  --image-ids imageTag=123-STG-2026-FEB-12
```

#### Issue 4: Trivy Scan Blocking Deployment

**Symptom**: `⛔ CRITICAL vulnerabilities exceed threshold (found: 3, max: 0)`

**Solution 1: Update Base Image**
```dockerfile
# Change from:
FROM node:14
# To:
FROM node:20-alpine  # Alpine images often have fewer vulnerabilities
```

**Solution 2: Accept Risk (Temporary)**

Edit [services.gvy](services.gvy) line ~265:
```groovy
def MAX_CRITICAL_VULNS = 3  // Increase threshold temporarily
```

**Solution 3: Exclude False Positives**

Create `.trivyignore` file in source directory:
```
CVE-2023-xxxxx  # False positive: Not applicable to our usage
CVE-2022-yyyyy  # Known issue: Fixed in runtime config
```

#### Issue 5: Service Not Auto-Scaling

**Symptom**: SQS queue has 500 messages, but ECS service stays at 1 task.

**Debugging**:
```bash
# Check autoscaling target
aws application-autoscaling describe-scalable-targets \
  --service-namespace ecs \
  --resource-ids service/ecs-cluster-name/ecs-service-name-01

# Check CloudWatch alarm state
aws cloudwatch describe-alarms \
  --alarm-names ecs-service-name-01-sqs-high

# Check alarm history
aws cloudwatch describe-alarm-history \
  --alarm-name ecs-service-name-01-sqs-high \
  --max-records 10
```

**Common Fixes**:
- **Alarm in INSUFFICIENT_DATA state**: Queue doesn't have metrics yet (wait 5 minutes)
- **Threshold too high**: Lower `scale_out_threshold` in config
- **Wrong queue name**: Verify `alarm_dimensions.QueueName` matches actual queue
- **Service at max capacity**: Increase `max_capacity` in autoscaling config

#### Issue 6: ALB Health Checks Failing

**Symptom**: ALB shows targets as `unhealthy`, ECS tasks keep restarting.

**Debugging**:
```bash
# Check target health
aws elbv2 describe-target-health \
  --target-group-arn arn:aws:elasticloadbalancing:us-west-2:123456789012:targetgroup/tg-ecs-service-name-02/...

# Check health check configuration
aws elbv2 describe-target-groups \
  --target-group-arns arn:... \
  --query 'TargetGroups[0].HealthCheckPath'
```

**Common Fixes**:
1. **Wrong health check path**:
   ```json
   "alb": {
     "healthCheck": {
       "path": "/api/health",  // Ensure this endpoint exists
       "matcher": "200"
     }
   }
   ```

2. **Security group blocking ALB → ECS**:
   ```bash
   # Allow ALB security group to reach ECS tasks
   aws ec2 authorize-security-group-ingress \
     --group-id SECURITY-GROUP-ID \
     --protocol tcp \
     --port 8080 \
     --source-group ALB-SECURITY-GROUP-ID
   ```

3. **Application not listening on correct port**:
   ```dockerfile
   # Ensure app listens on containerPort
   EXPOSE 8080
   CMD ["node", "server.js"]  # Must bind to 0.0.0.0:8080
   ```

### Getting Help

**Internal Resources**:
- **Jenkins Logs**: Click on build number → Console Output
- **CloudWatch Insights**: Query logs across all services
- **Terraform Outputs**: View resource ARNs with `terraform output`

**AWS Support**:
```bash
# Create support case
aws support create-case \
  --subject "ECS service not starting" \
  --service-code "amazon-ecs" \
  --severity-code "urgent" \
  --category-code "other" \
  --communication-body "Detailed issue description..." \
  --cc-email-addresses your-email@example.com
```

**Community Resources**:
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/)
- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Jenkins Pipeline Syntax](https://www.jenkins.io/doc/book/pipeline/syntax/)

---

## 🔒 Security Considerations

### IAM Role Least Privilege

#### Task Execution Role
**Required Permissions** (minimum):
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ecr:GetAuthorizationToken",
        "ecr:BatchCheckLayerAvailability",
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchGetImage"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:*:*:log-group:/ecs/*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:GetObjectVersion"
      ],
      "Resource": "arn:aws:s3:::S3-BUCKET-NAME/path/to/*.env"
    }
  ]
}
```

#### Task Role (Application Runtime)
**Example for SQS-consuming service**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes"
      ],
      "Resource": "arn:aws:sqs:us-west-2:123456789012:SQS-QUEUE-NAME-01.fifo"
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject"
      ],
      "Resource": "arn:aws:s3:::my-app-bucket/*"
    }
  ]
}
```

### Secrets Management

#### Environment Files (Recommended)
Store secrets in S3 environment files instead of baking into images:

```bash
# Create env file
cat > ecs-service-name-01.env <<EOF
DATABASE_PASSWORD=secret123
API_KEY=abc-def-ghi
REDIS_URL=redis://...
EOF

# Upload with encryption
aws s3 cp ecs-service-name-01.env \
  s3://S3-BUCKET-NAME/path/to/ecs-service-name-01.env \
  --sse AES256

# Grant task execution role access
aws iam put-role-policy \
  --role-name ecsTaskExecutionRole \
  --policy-name S3EnvFileAccess \
  --policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Action": ["s3:GetObject"],
      "Resource": "arn:aws:s3:::S3-BUCKET-NAME/path/to/*.env"
    }]
  }'
```

#### AWS Secrets Manager (Alternative)
For highly sensitive secrets:

```bash
# Create secret
aws secretsmanager create-secret \
  --name /ecs/ecs-service-name-01/db-password \
  --secret-string "super-secret-password"

# Reference in task definition (not using env files)
{
  "secrets": [
    {
      "name": "DB_PASSWORD",
      "valueFrom": "arn:aws:secretsmanager:us-west-2:123456789012:secret:/ecs/ecs-service-name-01/db-password"
    }
  ]
}
```

### Network Security

#### Security Group Best Practices
```bash
# Minimal security group for non-ALB service
aws ec2 create-security-group \
  --group-name ecs-service-01-sg \
  --description "SG for ecs-service-name-01"

# Allow outbound HTTPS (ECR, S3, CloudWatch)
aws ec2 authorize-security-group-egress \
  --group-id sg-xxxxx \
  --ip-permissions IpProtocol=tcp,FromPort=443,ToPort=443,IpRanges='[{CidrIp=0.0.0.0/0}]'

# Deny all inbound (default)
```

#### VPC Endpoints (Cost Optimization + Security)
Reduce NAT Gateway costs and improve security:

```bash
# Create VPC endpoints for AWS services
aws ec2 create-vpc-endpoint \
  --vpc-id vpc-xxxxx \
  --service-name com.amazonaws.us-west-2.ecr.dkr \
  --route-table-ids rtb-xxxxx

aws ec2 create-vpc-endpoint \
  --vpc-id vpc-xxxxx \
  --service-name com.amazonaws.us-west-2.ecr.api \
  --route-table-ids rtb-xxxxx

aws ec2 create-vpc-endpoint \
  --vpc-id vpc-xxxxx \
  --service-name com.amazonaws.us-west-2.s3 \
  --route-table-ids rtb-xxxxx
```

### Container Security

#### Trivy Integration
The pipeline blocks deployments with known vulnerabilities:

```groovy
// services.gvy configuration
def MAX_CRITICAL_VULNS = 0   // Zero tolerance
def MAX_HIGH_VULNS = 5        // Allow up to 5 HIGH
def MAX_MEDIUM_VULNS = 50     // Warning only
```

#### Dockerfile Best Practices
```dockerfile
# Use minimal base images
FROM node:20-alpine  # Alpine = smaller attack surface

# Run as non-root user
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

# Scan dependencies
RUN npm audit fix --audit-level=high

# Multi-stage builds (exclude build tools from runtime)
FROM node:20-alpine AS builder
WORKDIR /build
COPY package*.json ./
RUN npm ci --only=production

FROM node:20-alpine
COPY --from=builder /build/node_modules ./node_modules
COPY src ./src
USER node
CMD ["node", "src/index.js"]
```

### Terraform State Security

#### S3 Bucket Configuration
```bash
# Enable encryption at rest
aws s3api put-bucket-encryption \
  --bucket terraform-state-bucket \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'

# Enable versioning (rollback capability)
aws s3api put-bucket-versioning \
  --bucket terraform-state-bucket \
  --versioning-configuration Status=Enabled

# Block public access
aws s3api put-public-access-block \
  --bucket terraform-state-bucket \
  --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

---

## 💰 Cost Optimization

### Fargate Pricing Overview

**Fargate Compute Costs** (us-west-2, as of 2026):
- **FARGATE**: $0.04048/vCPU/hour, $0.004445/GB/hour
- **FARGATE_SPOT**: ~70% cheaper, subject to interruption

**Example Monthly Cost** (1 task, 1 vCPU, 2 GB, 24/7):
```
FARGATE:      ($0.04048 * 1) + ($0.004445 * 2) = $0.04937/hour
              $0.04937 * 730 hours = $36.04/month

FARGATE_SPOT: $36.04 * 0.30 = $10.81/month (70% savings)
```

### Cost Reduction Strategies

#### 1. Use FARGATE_SPOT for Non-Production
Already configured by default in [modules/ecs-service/main.tf](modules/ecs-service/main.tf):

```hcl
capacity_provider_strategies = [
  {
    capacity_provider = "FARGATE_SPOT"
    base              = 0
    weight            = 1
  }
]
```

#### 2. Right-Size Resources
Review [CloudWatch Container Insights](https://console.aws.amazon.com/cloudwatch/):

```bash
# Get average CPU/memory utilization over 7 days
aws cloudwatch get-metric-statistics \
  --namespace AWS/ECS \
  --metric-name CPUUtilization \
  --dimensions Name=ServiceName,Value=ecs-service-name-01 Name=ClusterName,Value=ecs-cluster-name \
  --start-time 2026-02-05T00:00:00Z \
  --end-time 2026-02-12T00:00:00Z \
  --period 86400 \
  --statistics Average

# If average CPU < 50%, consider reducing CPU allocation
```

**Adjustment**:
```json
// services-config.json
"resources": {
  "cpu": "512",    // Reduced from 1024
  "memory": "1024"  // Reduced from 2048
}
```

#### 3. Optimize Autoscaling

**Aggressive Scale-In**:
```json
"autoscaling": {
  "minInstances": 1,           // Scale to zero during idle (use 1 for availability)
  "maxInstances": 10,          // Cap max spend
  "thresholdMessages": 50,     // Lower threshold = faster scale-out
  "sqsName": "..."
}
```

**Cooldown Tuning**:
```hcl
// modules/autoscaling/main.tf
scale_in_cooldown = 600  // 10 minutes: aggressive cost reduction
```

#### 4. Log Retention Optimization
Default: 30 days. Reduce for non-critical services:

```hcl
// main.tf
log_retention_days = 7  // Reduced from 30
```

**Estimated Savings**: $0.50/GB/month → ~$0.12/GB/month (shorter retention)

#### 5. VPC Endpoints (Eliminate NAT Gateway)
**NAT Gateway Cost**: $0.045/hour + $0.045/GB data processed = ~$33/month + data transfer

**VPC Endpoint Cost**: $0.01/hour = ~$7/month (70% savings)

Create endpoints for:
- `com.amazonaws.us-west-2.ecr.dkr`
- `com.amazonaws.us-west-2.ecr.api`
- `com.amazonaws.us-west-2.s3`
- `com.amazonaws.us-west-2.logs`

#### 6. Schedule Non-Production Environments
For staging environments, consider shutting down nights/weekends:

```bash
# Scale to zero at 8 PM
aws ecs update-service \
  --cluster ecs-cluster-name \
  --service ecs-service-name-01 \
  --desired-count 0

# Scale back up at 8 AM
aws ecs update-service \
  --cluster ecs-cluster-name \
  --service ecs-service-name-01 \
  --desired-count 1
```

**Automate with EventBridge**:
```json
{
  "schedule": "cron(0 20 * * ? *)",  // 8 PM UTC
  "target": {
    "arn": "arn:aws:ecs:us-west-2:123456789012:cluster/ecs-cluster-name",
    "ecsParameters": {
      "taskDefinitionArn": "ecs-service-name-01",
      "launchType": "FARGATE",
      "desiredCount": 0
    }
  }
}
```

**Estimated Savings**: 60% reduction (12 hours/day off * 7 days = 84 hours saved/week)

### Monitoring Costs

#### AWS Cost Explorer
Filter by tags:
```bash
# View costs by CostApp tag
aws ce get-cost-and-usage \
  --time-period Start=2026-02-01,End=2026-02-28 \
  --granularity DAILY \
  --metrics BlendedCost \
  --group-by Type=TAG,Key=CostApp
```

#### Set Budgets
```bash
aws budgets create-budget \
  --account-id 123456789012 \
  --budget '{
    "BudgetName": "ECS-Monthly-Budget",
    "BudgetLimit": {"Amount": "500", "Unit": "USD"},
    "TimeUnit": "MONTHLY",
    "BudgetType": "COST"
  }' \
  --notifications-with-subscribers '[{
    "Notification": {
      "NotificationType": "ACTUAL",
      "ComparisonOperator": "GREATER_THAN",
      "Threshold": 80
    },
    "Subscribers": [{
      "SubscriptionType": "EMAIL",
      "Address": "team@example.com"
    }]
  }]'
```

---

## 📚 Additional Resources

### Repository Structure
```
.
├── services-config.json          # Central configuration (all 11 services)
├── services.gvy                  # Jenkins pipeline (908 lines)
├── main.tf                       # Root Terraform module
├── variables.tf                  # Root module variables (314 lines)
├── outputs.tf                    # Root module outputs
├── backend.tf                    # S3 backend configuration
├── check-resources.sh            # AWS resource validation script (272 lines)
├── get-image-uri-rc.py           # Python script for ECR image retrieval (329 lines)
├── README.md                     # This file
└── modules/
    ├── ecs-service/              # ECS Fargate service module
    │   ├── main.tf               # Service, task definition, ALB resources
    │   ├── variables.tf          # Module inputs
    │   ├── outputs.tf            # Module outputs
    │   ├── versions.tf           # Provider version constraints
    │   └── README.md             # Module documentation
    └── autoscaling/              # SQS-based autoscaling module
        ├── main.tf               # Autoscaling target, policies, alarms
        ├── variables.tf          # Module inputs
        ├── outputs.tf            # Module outputs
        ├── versions.tf           # Provider version constraints
        └── README.md             # Module documentation
```

### Key Files Reference

| File | Lines | Purpose |
|------|-------|---------|
| [services-config.json](services-config.json) | 493 | Service definitions and global settings |
| [services.gvy](services.gvy) | 908 | Jenkins pipeline: build, scan, deploy |
| [main.tf](main.tf) | 125 | Root module: orchestrates service deployment |
| [variables.tf](variables.tf) | 314 | Terraform input variables with validation |
| [check-resources.sh](check-resources.sh) | 272 | Validates AWS prerequisites |
| [get-image-uri-rc.py](get-image-uri-rc.py) | 329 | Queries current ECS task image URI |

### External Documentation

- **AWS ECS**: [User Guide](https://docs.aws.amazon.com/ecs/)
- **Terraform AWS Provider**: [Registry](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- **Jenkins Pipeline**: [Syntax Reference](https://www.jenkins.io/doc/book/pipeline/syntax/)
- **Trivy**: [Documentation](https://aquasecurity.github.io/trivy/)
- **Docker Multi-Stage Builds**: [Best Practices](https://docs.docker.com/develop/develop-images/multistage-build/)

### Related Tools

- **[Terragrunt](https://terragrunt.gruntwork.io/)**: DRY Terraform configurations
- **[Checkov](https://www.checkov.io/)**: Terraform security scanning
- **[AWS Copilot](https://aws.github.io/copilot-cli/)**: Alternative ECS deployment tool
- **[Datadog](https://www.datadoghq.com/)** / **[New Relic](https://newrelic.com/)**: APM for ECS services

---

## 🤝 Contributing

### Making Changes

1. **Create Feature Branch**:
   ```bash
   git checkout -b feature/add-service-13
   ```

2. **Update Configuration**:
   - Edit [services-config.json](services-config.json)
   - Update [services.gvy](services.gvy) parameter list if adding services
   - Update module versions if needed

3. **Test Locally**:
   ```bash
   # Validate JSON syntax
   jq . services-config.json > /dev/null

   # Validate Terraform
   terraform validate

   # Run Terraform plan (dry run)
   terraform plan -var-file=test.tfvars
   ```

4. **Submit Pull Request**:
   - Include clear description of changes
   - Reference related tickets/issues
   - Attach Terraform plan output

### Code Review Guidelines

Reviewers should verify:
- ✅ Configuration follows established patterns
- ✅ Resource limits are appropriate (CPU/memory)
- ✅ IAM roles follow least privilege
- ✅ Tags include required cost allocation keys
- ✅ Security groups are scoped appropriately
- ✅ No hardcoded secrets (use env files/Secrets Manager)
- ✅ Terraform formatting: `terraform fmt -check`

---

##  Support

**Primary Contact**: Engineering Team  
**Email**: infrastructure@company-a.example  
**Slack**: #ecs-platform-support  

**On-Call Rotation**: [PagerDuty Schedule](https://company-a.pagerduty.com)

---

**Last Updated**: February 12, 2026  
**Version**: 2.0  
**Maintainers**: Cloud Infrastructure Team

---
## 🧑‍💻 Author
*Md. Sarowar Alam*  
Lead DevOps Engineer, Hogarth Worldwide  
📧 Email: sarowar@hotmail.com  
🔗 LinkedIn: https://www.linkedin.com/in/sarowar/
---
