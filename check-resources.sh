#!/bin/bash
# AWS Resource Validation Script for ECS Multi-Service Non-Production Environment
# Profile: aws-profile-name
# Region: us-west-2

PROFILE="aws-profile-name"
REGION="us-west-2"

echo "========================================"
echo "Validating AWS Resources for Root Module"
echo "Profile: $PROFILE"
echo "Region: $REGION"
echo "========================================"
echo ""

# 1. ECS CLUSTER
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. ECS Cluster"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws ecs describe-clusters \
  --clusters ecs-cluster-name \
  --region $REGION \
  --profile $PROFILE \
  --query 'clusters[0].[clusterName,status,activeServicesCount,runningTasksCount]' \
  --output table
echo ""

# 2. IAM ROLES
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "2. IAM Task Roles"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "STG Task Role:"
aws iam get-role \
  --role-name staging-resources-access-role \
  --profile $PROFILE \
  --query 'Role.[RoleName,Arn,CreateDate]' \
  --output table

echo "Mainline Task Role:"
aws iam get-role \
  --role-name mainline-resources-access-role \
  --profile $PROFILE \
  --query 'Role.[RoleName,Arn,CreateDate]' \
  --output table

echo "Execution Role:"
aws iam get-role \
  --role-name ecsTaskExecutionRole \
  --profile $PROFILE \
  --query 'Role.[RoleName,Arn,CreateDate]' \
  --output table

echo "RC Image URI Extractor Role (jenkins-ecr-role):"
aws iam get-role \
  --role-name jenkins-ecr-role \
  --profile $PROFILE \
  --query 'Role.[RoleName,Arn,CreateDate]' \
  --output table
echo ""

# 3. VPC
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "3. VPC (ecs-service-name-02)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws ec2 describe-vpcs \
  --vpc-ids VPC-ID \
  --region $REGION \
  --profile $PROFILE \
  --query 'Vpcs[0].[VpcId,State,CidrBlock,IsDefault,Tags[?Key==`Name`].Value|[0]]' \
  --output table
echo ""

# 4. SUBNETS
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "4. Subnets"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws ec2 describe-subnets \
  --subnet-ids \
    SUBNET-ID \
    SUBNET-ID-2 \
  --region $REGION \
  --profile $PROFILE \
  --query 'Subnets[].[SubnetId,AvailabilityZone,CidrBlock,State,VpcId,Tags[?Key==`Name`].Value|[0]]' \
  --output table
echo ""

# 5. SECURITY GROUPS
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "5. Security Groups"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws ec2 describe-security-groups \
  --group-ids \
    SECURITY-GROUP-ID \
    SECURITY-GROUP-ID-3 \
    SECURITY-GROUP-ID-2 \
  --region $REGION \
  --profile $PROFILE \
  --query 'SecurityGroups[].[GroupId,GroupName,Description,VpcId]' \
  --output table
echo ""

# 6. SQS QUEUES
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "6. SQS Queues (for Autoscaling)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

declare -a queues=(
  "SQS-QUEUE-NAME-01.fifo"
  "SQS-QUEUE-NAME-03.fifo"
  "SQS-QUEUE-NAME-04"
  "SQS-QUEUE-NAME-05.fifo"
  "SQS-QUEUE-NAME-06.fifo"
  "SQS-QUEUE-NAME-07.fifo"
  "SQS-QUEUE-NAME-08.fifo"
  "SQS-QUEUE-NAME-09"
  "SQS-QUEUE-NAME-10.fifo"
  "SQS-QUEUE-NAME-11.fifo"
)

for queue in "${queues[@]}"; do
  echo "Checking: $queue"
  aws sqs get-queue-url \
    --queue-name "$queue" \
    --region $REGION \
    --profile $PROFILE \
    --output text 2>/dev/null
  
  if [ $? -eq 0 ]; then
    aws sqs get-queue-attributes \
      --queue-url "$(aws sqs get-queue-url --queue-name "$queue" --region $REGION --profile $PROFILE --output text)" \
      --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible \
      --region $REGION \
      --profile $PROFILE \
      --query 'Attributes' \
      --output table
  else
    echo "  ❌ Queue not found: $queue"
  fi
  echo ""
done

# 7. S3 BUCKET (for env files)
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "7. S3 Bucket (Environment Files)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws s3api head-bucket \
  --bucket S3-BUCKET-NAME \
  --profile $PROFILE 2>/dev/null

if [ $? -eq 0 ]; then
  echo "✅ Bucket exists: S3-BUCKET-NAME"
  echo ""
  echo "Environment files:"
  aws s3 ls s3://S3-BUCKET-NAME/env-files/ \
    --recursive \
    --profile $PROFILE \
    --human-readable \
    --summarize
else
  echo "❌ Bucket not accessible: S3-BUCKET-NAME"
fi
echo ""

# 8. ECR REPOSITORY
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "8. ECR Repository"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws ecr describe-repositories \
  --repository-names ecr-repository-name \
  --region $REGION \
  --profile $PROFILE \
  --query 'repositories[0].[repositoryName,repositoryUri,createdAt]' \
  --output table 2>/dev/null

if [ $? -ne 0 ]; then
  echo "Note: Checking if services use individual ECR repos..."
  aws ecr describe-repositories \
    --region $REGION \
    --profile $PROFILE \
    --query 'repositories[].[repositoryName,repositoryUri]' \
    --output table | grep -E "ecs-service"
fi
echo ""

# 9. ALB RESOURCES (for ecs-service-name-02)
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "9. Application Load Balancer (Portal Service)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws elbv2 describe-load-balancers \
  --names ALB-NAME \
  --region $REGION \
  --profile $PROFILE \
  --query 'LoadBalancers[0].[LoadBalancerName,DNSName,State.Code,VpcId,Type]' \
  --output table
echo ""

echo "ALB Listener (HTTPS:443) - Updated ARN:"
aws elbv2 describe-listeners \
  --listener-arns "arn:aws:elasticloadbalancing:us-west-2:AWS-ACCOUNT-ID:listener/app/ALB-NAME/ALB-ID/LISTENER-ID" \
  --region $REGION \
  --profile $PROFILE \
  --query 'Listeners[0].[ListenerArn,Port,Protocol,DefaultActions[0].Type]' \
  --output table 2>/dev/null

if [ $? -ne 0 ]; then
  echo "  ⚠️  Specified listener not found. Fetching all listeners for this ALB:"
  ALB_ARN=$(aws elbv2 describe-load-balancers \
    --names ALB-NAME \
    --region $REGION \
    --profile $PROFILE \
    --query 'LoadBalancers[0].LoadBalancerArn' \
    --output text)
  
  aws elbv2 describe-listeners \
    --load-balancer-arn "$ALB_ARN" \
    --region $REGION \
    --profile $PROFILE \
    --query 'Listeners[].[ListenerArn,Port,Protocol]' \
    --output table
fi
echo ""

# 10. TERRAFORM STATE BUCKET
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "10. Terraform State Bucket"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
aws s3api head-bucket \
  --bucket terraform-state-bucket \
  --profile $PROFILE 2>/dev/null

if [ $? -eq 0 ]; then
  echo "✅ Bucket exists: terraform-state-bucket"
  echo ""
  echo "State files in ecs/bs/non-production/single/:"
  aws s3 ls s3://terraform-state-bucket/ecs/services/non-production/single/ \
    --profile $PROFILE \
    --human-readable
  
  if [ $? -ne 0 ]; then
    echo "  ⚠️  No state files found yet (expected for new deployment)"
  fi
else
  echo "❌ Bucket not accessible: terraform-state-bucket"
fi
echo ""

# SUMMARY
echo "========================================"
echo "Validation Complete"
echo "========================================"
echo ""
echo "Review the output above for any missing resources."
echo "Expected resources:"
echo "  • 1 ECS Cluster: ecs-cluster-name"
echo "  • 4 IAM Roles:"
echo "    - staging-resources-access-role"
echo "    - mainline-resources-access-role"
echo "    - ecsTaskExecutionRole"
echo "    - jenkins-ecr-role"
echo "  • 1 VPC: VPC-ID"
echo "  • 2 Subnets: SUBNET-ID, SUBNET-ID-2"
echo "  • 3 Security Groups: SECURITY-GROUP-ID, SECURITY-GROUP-ID-3, SECURITY-GROUP-ID-2"
echo "  • 10 SQS Queues (8 with autoscaling enabled)"
echo "  • 1 S3 Bucket (env files): S3-BUCKET-NAME"
echo "  • 1 ECR Repository: ecr-repository-name"
echo "  • 1 ALB: ALB-NAME"
echo "  • 1 ALB Listener: arn:...0161b9a50ca3fed9/39efc448b152fdb3"
echo "  • 1 Terraform State Bucket: terraform-state-bucket"
echo ""
echo "✅ = Resource exists and accessible"
echo "❌ = Resource not found or not accessible"
echo "⚠️  = Warning or additional information"