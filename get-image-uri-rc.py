#!/usr/bin/env python3
"""
ECS Task Image URI Retriever

This script retrieves the current Docker image URI for a running ECS service
by assuming an IAM role and querying the ECS service and task definition.

Usage:
    python get-image-uri-rc.py <cluster_name> <service_name> <iam_role_arn> [aws_region]

Example:
    python get-image-uri-rc.py my-cluster my-service arn:aws:iam::123456789012:role/MyRole us-west-2
"""

import boto3
import sys
import logging
from typing import Optional, Dict, Any
from botocore.exceptions import ClientError, BotoCoreError
from time import sleep

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class ECSImageRetriever:
    """Retrieves Docker image URIs from ECS services using IAM role assumption."""
    
    MAX_RETRIES = 10
    INITIAL_BACKOFF = 1
    MAX_BACKOFF = 60
    
    def __init__(self, role_arn: str, region: str = 'us-west-2', session_name: str = 'ecs-image-retriever'):
        """
        Initialize the ECS Image Retriever.
        
        Args:
            role_arn: The ARN of the IAM role to assume
            region: AWS region (default: us-west-2)
            session_name: Name for the assumed role session
        """
        self.role_arn = role_arn
        self.region = region
        self.session_name = session_name
        self.ecs_client = None
        
    def _assume_role(self) -> Dict[str, Any]:
        """
        Assume the specified IAM role.
        
        Returns:
            Dictionary containing temporary credentials
            
        Raises:
            ClientError: If role assumption fails
        """
        try:
            logger.info(f"Assuming IAM role: {self.role_arn}")
            sts_client = boto3.client('sts', region_name=self.region)
            
            response = sts_client.assume_role(
                RoleArn=self.role_arn,
                RoleSessionName=self.session_name,
                DurationSeconds=3600
            )
            
            credentials = response['Credentials']
            logger.info("Successfully assumed IAM role")
            return credentials
            
        except ClientError as e:
            error_code = e.response['Error']['Code']
            error_msg = e.response['Error']['Message']
            logger.error(f"Failed to assume role: {error_code} - {error_msg}")
            raise
            
    def _initialize_ecs_client(self) -> None:
        """Initialize ECS client with assumed role credentials."""
        try:
            credentials = self._assume_role()
            
            self.ecs_client = boto3.client(
                'ecs',
                region_name=self.region,
                aws_access_key_id=credentials['AccessKeyId'],
                aws_secret_access_key=credentials['SecretAccessKey'],
                aws_session_token=credentials['SessionToken']
            )
            
        except Exception as e:
            logger.error(f"Failed to initialize ECS client: {str(e)}")
            raise
            
    def _exponential_backoff(self, retry_count: int) -> int:
        """
        Calculate exponential backoff time.
        
        Args:
            retry_count: Current retry attempt number
            
        Returns:
            Wait time in seconds
        """
        wait_time = min(self.INITIAL_BACKOFF * (2 ** retry_count), self.MAX_BACKOFF)
        return wait_time
        
    def get_service_task_definition(self, cluster_name: str, service_name: str) -> str:
        """
        Get the task definition ARN for an ECS service.
        
        Args:
            cluster_name: Name of the ECS cluster
            service_name: Name of the ECS service
            
        Returns:
            Task definition ARN
            
        Raises:
            ValueError: If service not found or invalid
            ClientError: If AWS API call fails
        """
        retry_count = 0
        
        while retry_count < self.MAX_RETRIES:
            try:
                logger.info(f"Describing service: {service_name} in cluster: {cluster_name}")
                
                response = self.ecs_client.describe_services(
                    cluster=cluster_name,
                    services=[service_name]
                )
                
                # Validate response
                if not response.get('services'):
                    raise ValueError(f"Service '{service_name}' not found in cluster '{cluster_name}'")
                    
                service = response['services'][0]
                
                # Check service status
                if service.get('status') != 'ACTIVE':
                    logger.warning(f"Service status is: {service.get('status')}")
                    
                task_definition_arn = service['taskDefinition']
                logger.info(f"Found task definition: {task_definition_arn}")
                
                return task_definition_arn
                
            except ClientError as e:
                error_code = e.response['Error']['Code']
                
                if error_code in ['ThrottlingException', 'RequestLimitExceeded']:
                    wait_time = self._exponential_backoff(retry_count)
                    logger.warning(f"{error_code} encountered. Retrying in {wait_time}s (attempt {retry_count + 1}/{self.MAX_RETRIES})")
                    sleep(wait_time)
                    retry_count += 1
                    
                elif error_code == 'ClusterNotFoundException':
                    raise ValueError(f"Cluster '{cluster_name}' not found")
                    
                elif error_code == 'ServiceNotFoundException':
                    raise ValueError(f"Service '{service_name}' not found in cluster '{cluster_name}'")
                    
                else:
                    logger.error(f"AWS API error: {error_code} - {e.response['Error']['Message']}")
                    raise
                    
        raise Exception(f"Max retries ({self.MAX_RETRIES}) exceeded while describing service")
        
    def get_image_from_task_definition(self, task_definition_arn: str, container_name: Optional[str] = None) -> str:
        """
        Extract image URI from task definition.
        
        Args:
            task_definition_arn: ARN of the task definition
            container_name: Specific container name (optional, defaults to first container)
            
        Returns:
            Docker image URI
            
        Raises:
            ValueError: If task definition or container not found
            ClientError: If AWS API call fails
        """
        retry_count = 0
        
        while retry_count < self.MAX_RETRIES:
            try:
                logger.info(f"Describing task definition: {task_definition_arn}")
                
                response = self.ecs_client.describe_task_definition(
                    taskDefinition=task_definition_arn
                )
                
                container_definitions = response['taskDefinition']['containerDefinitions']
                
                if not container_definitions:
                    raise ValueError("No container definitions found in task definition")
                    
                # Find the specific container or use the first one
                if container_name:
                    container = next(
                        (c for c in container_definitions if c['name'] == container_name),
                        None
                    )
                    if not container:
                        raise ValueError(f"Container '{container_name}' not found in task definition")
                else:
                    container = container_definitions[0]
                    logger.info(f"Using first container: {container['name']}")
                    
                image_uri = container['image']
                logger.info(f"Found image URI: {image_uri}")
                
                return image_uri
                
            except ClientError as e:
                error_code = e.response['Error']['Code']
                
                if error_code in ['ThrottlingException', 'RequestLimitExceeded']:
                    wait_time = self._exponential_backoff(retry_count)
                    logger.warning(f"{error_code} encountered. Retrying in {wait_time}s (attempt {retry_count + 1}/{self.MAX_RETRIES})")
                    sleep(wait_time)
                    retry_count += 1
                    
                else:
                    logger.error(f"AWS API error: {error_code} - {e.response['Error']['Message']}")
                    raise
                    
        raise Exception(f"Max retries ({self.MAX_RETRIES}) exceeded while describing task definition")
        
    def get_service_image_uri(self, cluster_name: str, service_name: str, container_name: Optional[str] = None) -> str:
        """
        Get the current image URI for an ECS service.
        
        Args:
            cluster_name: Name of the ECS cluster
            service_name: Name of the ECS service
            container_name: Specific container name (optional)
            
        Returns:
            Docker image URI
        """
        if not self.ecs_client:
            self._initialize_ecs_client()
            
        task_definition_arn = self.get_service_task_definition(cluster_name, service_name)
        image_uri = self.get_image_from_task_definition(task_definition_arn, container_name)
        
        return image_uri


def validate_arguments(args: list) -> tuple:
    """
    Validate command line arguments.
    
    Args:
        args: Command line arguments
        
    Returns:
        Tuple of (cluster_name, service_name, role_arn, region)
        
    Raises:
        ValueError: If arguments are invalid
    """
    if len(args) < 4:
        raise ValueError("Insufficient arguments provided")
        
    cluster_name = args[1].strip()
    service_name = args[2].strip()
    role_arn = args[3].strip()
    region = args[4].strip() if len(args) > 4 else 'us-west-2'
    
    if not cluster_name:
        raise ValueError("Cluster name cannot be empty")
    if not service_name:
        raise ValueError("Service name cannot be empty")
    if not role_arn or not role_arn.startswith('arn:aws:iam::'):
        raise ValueError("Invalid IAM role ARN format")
        
    return cluster_name, service_name, role_arn, region


def main():
    """Main execution function."""
    try:
        # Validate arguments
        if len(sys.argv) < 4:
            print(__doc__)
            print(f"\nError: Expected 3-4 arguments, got {len(sys.argv) - 1}")
            sys.exit(1)
            
        cluster_name, service_name, role_arn, region = validate_arguments(sys.argv)
        
        logger.info(f"Cluster: {cluster_name}")
        logger.info(f"Service: {service_name}")
        logger.info(f"Region: {region}")
        
        # Initialize retriever and get image URI
        retriever = ECSImageRetriever(role_arn=role_arn, region=region)
        image_uri = retriever.get_service_image_uri(cluster_name, service_name)
        
        # Output only the image URI for scripting purposes
        print(image_uri)
        sys.exit(0)
        
    except ValueError as e:
        logger.error(f"Validation error: {str(e)}")
        sys.exit(1)
        
    except ClientError as e:
        logger.error(f"AWS API error: {e.response['Error']['Code']} - {e.response['Error']['Message']}")
        sys.exit(2)
        
    except BotoCoreError as e:
        logger.error(f"AWS SDK error: {str(e)}")
        sys.exit(2)
        
    except Exception as e:
        logger.error(f"Unexpected error: {str(e)}")
        sys.exit(3)


if __name__ == "__main__":
    main()
