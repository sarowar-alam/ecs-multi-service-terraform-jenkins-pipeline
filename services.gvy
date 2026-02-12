import java.time.Instant
import org.jenkinsci.plugins.workflow.steps.FlowInterruptedException
import org.jenkinsci.plugins.workflow.steps.TimeoutStepExecution

pipeline {

    agent { label 'built-in' }

parameters {
    extendedChoice(
        name: 'TARGET_FUNCTION',
        type: 'PT_CHECKBOX',
        multiSelectDelimiter: ',',
        visibleItemCount: 11,  // Shows all items without scrolling
        value: 'ecs-service-name-01,ecs-service-name-02,ecs-service-name-03,ecs-service-name-04,ecs-service-name-05,ecs-service-name-06,ecs-service-name-07,ecs-service-name-08,ecs-service-name-09,ecs-service-name-10,ecs-service-name-11',
        description: 'Select the target Services (multiple selection allowed)'
    )
    string(
        name: 'branch',
        defaultValue: 'master', 
        description: 'Enter your Branch Name'
    )
    booleanParam(
        name: 'AUTO_APPROVE',
        defaultValue: true,
        description: 'Auto-approve Terraform apply (use with caution)'
    )
}

    environment {
        WORKSPACE_DIR = "${WORKSPACE}"
        CONFIG_FILE = "${WORKSPACE}/terraform/services/services-config.json"
        TERRAFORM_BASE_PATH = "terraform/services"
    }

  stages {

        stage('Load Configuration') {
            steps {
                script {
                    echo "Loading services configuration from JSON"
                    checkout scm
                    
                    def selectedServices = params.TARGET_FUNCTION.split(',')
                    echo "Selected Services: ${selectedServices.join(', ')}"
                    echo "Branch: ${params.branch}"
                    echo "Auto-approve: ${params.AUTO_APPROVE}"
                }
            }
        }

        stage('Deploy Services') {
            steps {
                script {
                    // Read JSON configuration inline to avoid serialization issues
                    echo "Reading JSON configuration from: ${CONFIG_FILE}"
                    if (!fileExists("${CONFIG_FILE}")) {
                        error "JSON configuration file not found at: ${CONFIG_FILE}"
                    }
                    
                    def jsonText = readFile("${CONFIG_FILE}")
                    // Parse JSON inline without storing JsonSlurper in a variable
                    def config = new groovy.json.JsonSlurper().parseText(jsonText)
                    
                    // Immediately clear jsonText to free memory
                    jsonText = null
                    
                    def selectedServices = params.TARGET_FUNCTION.split(',')
                    
                    // Extract all global config values as simple strings upfront
                    def awsAccountId = config.global.aws.accountId.toString()
                    def awsRegion = config.global.aws.region.toString()
                    def ecsCluster = config.global.ecs.cluster.toString()
                    def stgTaskRoleArn = config.global.ecs.stgTaskRoleArn.toString()
                    def mainlineTaskRoleArn = config.global.ecs.mainlineTaskRoleArn.toString()
                    def rcUriExtractorRole = config.global.ecs.rcUriExtractorRole.toString()
                    def terraformBasePath = config.global.terraform.basePath.toString()
                    def terraformStateBucket = config.global.terraform.stateBucket.toString()
                    def terraformStateKeyPrefix = config.global.terraform.stateKeyPrefix.toString()
                    def awsCredentialsId = config.global.credentials.terraform.toString()
                    def gitCredentialsId = config.global.credentials.git.toString()
                    def ecrRepo = config.global.build.ecrRepo.toString()
                    def tagCompany = config.global.tags.company.toString()
                    def tagOwner = config.global.tags.owner.toString()
                    def tagSystem = config.global.tags.system.toString()
                    
                    // Extract all service configurations as Maps of simple strings
                    def serviceConfigs = [:]
                    selectedServices.each { svc ->
                        def svcName = svc.trim()
                        if (!config.services.containsKey(svcName)) {
                            error "Service '${svcName}' not found in configuration"
                        }
                        def svcConfig = config.services[svcName]
                        serviceConfigs[svcName] = [
                            rcServiceName: svcConfig.rcServiceName.toString(),
                            envFile: svcConfig.ecs.envFile.toString(),
                            useEnvFile: svcConfig.ecs.useEnvFile.toString(),
                            cpuSize: svcConfig.resources.cpu.toString(),
                            memorySize: svcConfig.resources.memory.toString(),
                            ephemeralStorageEnabled: svcConfig.ephemeralStorage.enabled.toString(),
                            ephemeralStorageSize: svcConfig.ephemeralStorage.sizeInGiB.toString(),
                            autoscalingEnabled: svcConfig.autoscaling.enabled.toString(),
                            minInstances: svcConfig.autoscaling.minInstances.toString(),
                            maxInstances: svcConfig.autoscaling.maxInstances.toString(),
                            thresholdMessages: svcConfig.autoscaling.thresholdMessages.toString(),
                            sqsName: svcConfig.autoscaling.sqsName.toString(),
                            securityGroup: svcConfig.network.securityGroup.toString(),
                            subnet: svcConfig.network.subnet.toString(),
                            // Features
                            enableLoadBalancer: svcConfig.features?.enableLoadBalancer?.toString() ?: 'false',
                            enableSqsAutoscaling: svcConfig.features?.enableSqsAutoscaling?.toString() ?: 'true',
                            // ALB Configuration (optional, only for ALB-enabled services)
                            albEnabled: svcConfig.alb?.enabled?.toString() ?: 'false',
                            albListenerArn: svcConfig.alb?.listenerArn?.toString() ?: '',
                            albVpcId: svcConfig.alb?.vpcId?.toString() ?: '',
                            albHostHeader: svcConfig.alb?.hostHeader?.toString() ?: '',
                            albContainerPort: svcConfig.alb?.containerPort?.toString() ?: '80',
                            albTargetPort: svcConfig.alb?.targetPort?.toString() ?: '80',
                            albProtocol: svcConfig.alb?.protocol?.toString() ?: 'HTTP',
                            albHealthCheckGracePeriod: svcConfig.alb?.healthCheckGracePeriod?.toString() ?: '0',
                            albHealthCheckPath: svcConfig.alb?.healthCheck?.path?.toString() ?: '/',
                            albHealthCheckInterval: svcConfig.alb?.healthCheck?.interval?.toString() ?: '30',
                            albHealthCheckTimeout: svcConfig.alb?.healthCheck?.timeout?.toString() ?: '5',
                            albHealthCheckHealthyThreshold: svcConfig.alb?.healthCheck?.healthyThreshold?.toString() ?: '5',
                            albHealthCheckUnhealthyThreshold: svcConfig.alb?.healthCheck?.unhealthyThreshold?.toString() ?: '2',
                            albHealthCheckMatcher: svcConfig.alb?.healthCheck?.matcher?.toString() ?: '200',
                            // Build Configuration
                            gitRepo: svcConfig.build.gitRepo.toString(),
                            sourceSubdirectory: svcConfig.build.sourceSubdirectory.toString(),
                            dockerfilePath: svcConfig.build.dockerfilePath.toString(),
                            // Service-level Tags
                            tagEnvironment: svcConfig.tags.environment.toString(),
                            tagCostApp: svcConfig.tags.costApp.toString()
                        ]
                    }
                    
                    // Clear config object to prevent serialization issues
                    config = null
                    
                    // Track deployment results
                    def deployedServices = []
                    def skippedServices = []
                    def abortedServices = []
                    
                    // Deploy each selected service
                    selectedServices.each { serviceName ->
                        serviceName = serviceName.trim()
                        
                        // Get service config from pre-extracted Map
                        def svcCfg = serviceConfigs[serviceName]
                        def rcServiceName = svcCfg.rcServiceName
                        def envFile = svcCfg.envFile
                        def cpuSize = svcCfg.cpuSize
                        def memorySize = svcCfg.memorySize
                        def useEnvFile = svcCfg.useEnvFile
                        def ephemeralStorageEnabled = svcCfg.ephemeralStorageEnabled
                        def ephemeralStorageSize = svcCfg.ephemeralStorageSize
                        def autoscalingEnabled = svcCfg.autoscalingEnabled
                        def minInstances = svcCfg.minInstances
                        def maxInstances = svcCfg.maxInstances
                        def thresholdMessages = svcCfg.thresholdMessages
                        def sqsName = svcCfg.sqsName
                        def securityGroup = svcCfg.securityGroup
                        def subnet = svcCfg.subnet
                        // Features
                        def enableLoadBalancer = svcCfg.enableLoadBalancer
                        def enableSqsAutoscaling = svcCfg.enableSqsAutoscaling
                        // ALB Configuration
                        def albEnabled = svcCfg.albEnabled
                        def albListenerArn = svcCfg.albListenerArn
                        def albVpcId = svcCfg.albVpcId
                        def albHostHeader = svcCfg.albHostHeader
                        def albContainerPort = svcCfg.albContainerPort
                        def albTargetPort = svcCfg.albTargetPort
                        def albProtocol = svcCfg.albProtocol
                        def albHealthCheckGracePeriod = svcCfg.albHealthCheckGracePeriod
                        def albHealthCheckPath = svcCfg.albHealthCheckPath
                        def albHealthCheckInterval = svcCfg.albHealthCheckInterval
                        def albHealthCheckTimeout = svcCfg.albHealthCheckTimeout
                        def albHealthCheckHealthyThreshold = svcCfg.albHealthCheckHealthyThreshold
                        def albHealthCheckUnhealthyThreshold = svcCfg.albHealthCheckUnhealthyThreshold
                        def albHealthCheckMatcher = svcCfg.albHealthCheckMatcher
                        // Build Configuration
                        def gitRepo = svcCfg.gitRepo
                        def gitBranch = params.branch
                        def sourceSubdirectory = svcCfg.sourceSubdirectory
                        def dockerfilePath = svcCfg.dockerfilePath
                        // Service-level Tags
                        def serviceTagEnvironment = svcCfg.tagEnvironment
                        def serviceTagCostApp = svcCfg.tagCostApp
                        
                        // Determine correct task role based on service name
                        // Services 07-11 are mainline, 01-06 are STG
                        def serviceNumber = serviceName.replaceAll(/^ecs-service-name-/, '').toInteger()
                        def taskRoleArn = (serviceNumber >= 7) ? mainlineTaskRoleArn : stgTaskRoleArn
                        
                        def imageUri = ""
                        
                        echo "=================================================="
                        echo "Deploying Service: ${serviceName}"
                        echo "Git Repository: ${gitRepo}"
                        echo "Git Branch: ${gitBranch}"
                        echo "Source Directory: ${sourceSubdirectory}"
                        echo "ALB Enabled: ${enableLoadBalancer}"
                        echo "Autoscaling Enabled: ${autoscalingEnabled}"
                        echo "Ephemeral Storage: ${ephemeralStorageEnabled} (${ephemeralStorageSize} GiB)"
                        echo "=================================================="
                        
                        // Checkout Source Code
                        echo "**********************************************"
                        echo "*** Step 1/8: Checkout Source Code ***********"
                        echo "**********************************************"
                        echo "Repository: ${gitRepo}"
                        echo "Branch: ${gitBranch}"
                        echo "Subdirectory: ${sourceSubdirectory}"
                        
                        dir("sourceCode-${serviceName}") {
                            git(
                                url: gitRepo,
                                branch: gitBranch,
                                credentialsId: gitCredentialsId
                            )
                        }
                        echo "Source code checked out successfully"
                        
                        // Build Docker Image
                        echo "**********************************************"
                        echo "*** Step 2/8: Build Docker Image *************"
                        echo "**********************************************"
                        def buildTimestamp = new Date().format('yyyy-MMM-dd-HH-mm-ss').toUpperCase()
                        def imageTag = "${BUILD_NUMBER}-${serviceTagEnvironment.toUpperCase()}-${buildTimestamp}"
                        def localImageName = "${serviceName}:${imageTag}"
                        def ecrImageUri = "${ecrRepo}/${serviceName}:${imageTag}"
                        
                        def buildPath = "${WORKSPACE}/sourceCode-${serviceName}"
                        if (sourceSubdirectory && !sourceSubdirectory.isEmpty()) {
                            buildPath = "${buildPath}/${sourceSubdirectory}"
                        }
                        
                        echo "Building image: ${localImageName}"
                        echo "Build context: ${buildPath}"
                        echo "Dockerfile: ${dockerfilePath}"
                        
                        sh """
                            cd ${buildPath}
                            docker build -t ${localImageName} -f ${dockerfilePath} .
                        """
                        
                        echo "Docker image built successfully: ${localImageName}"
                        
                        // Trivy Security Scan on Local Image
                        echo "**********************************************"
                        echo "*** Step 3/8: Trivy Security Scan ************"
                        echo "**********************************************"
                        echo "Scanning service: ${serviceName}"
                        try {
                            def trivyOutput = sh(
                                script: """
                                    set +e
                                    trivy image --format json --exit-code 0 --severity CRITICAL,HIGH,MEDIUM ${localImageName} > /tmp/trivy-report-${serviceName}-${BUILD_NUMBER}.json
                                    trivy image --format table --exit-code 0 --severity CRITICAL,HIGH,MEDIUM ${localImageName}
                                """,
                                returnStdout: true
                            ).trim()
                            
                            echo "=== TRIVY SCAN RESULTS FOR ${serviceName} ==="
                            echo trivyOutput
                            echo "=== END TRIVY SCAN RESULTS ==="
                            
                            // Parse JSON report for accurate counts
                            def jsonReport = sh(
                                script: """
                                    if [ -f /tmp/trivy-report-${serviceName}-${BUILD_NUMBER}.json ]; then
                                        cat /tmp/trivy-report-${serviceName}-${BUILD_NUMBER}.json | python3 -c "
import json, sys
data = json.load(sys.stdin)
critical = high = medium = 0
if 'Results' in data:
    for result in data.get('Results', []):
        for vuln in result.get('Vulnerabilities', []):
            severity = vuln.get('Severity', '')
            if severity == 'CRITICAL':
                critical += 1
            elif severity == 'HIGH':
                high += 1
            elif severity == 'MEDIUM':
                medium += 1
print(f'{critical},{high},{medium}')
                                        "
                                        rm -f /tmp/trivy-report-${serviceName}-${BUILD_NUMBER}.json
                                    else
                                        echo "0,0,0"
                                    fi
                                """,
                                returnStdout: true
                            ).trim()
                            
                            def counts = jsonReport.split(',')
                            def criticalCount = counts[0].toInteger()
                            def highCount = counts[1].toInteger()
                            def mediumCount = counts[2].toInteger()
                            def totalCount = criticalCount + highCount + mediumCount
                            
                            echo """
╔═══════════════════════════════════════════════════════════════════╗
║           TRIVY SECURITY SCAN REPORT - ${serviceName}             
╠═══════════════════════════════════════════════════════════════════╣
║ Image: ${localImageName}
║ Scan Date: ${new Date().format('yyyy-MM-dd HH:mm:ss')}
║ Build Number: ${BUILD_NUMBER}
╠═══════════════════════════════════════════════════════════════════╣
║                     VULNERABILITY SUMMARY                         ║
╠═══════════════════════════════════════════════════════════════════╣
║ 🔴 CRITICAL Vulnerabilities: ${criticalCount}
║ 🟠 HIGH Vulnerabilities:     ${highCount}
║ 🟡 MEDIUM Vulnerabilities:   ${mediumCount}
║ ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
║ 📊 TOTAL Vulnerabilities:    ${totalCount}
╠═══════════════════════════════════════════════════════════════════╣
║                          SCAN STATUS                              ║
╠═══════════════════════════════════════════════════════════════════╣"""
                            
                            // Ask for user approval if any vulnerabilities found
                            def shouldPushToECR = true
                            if (criticalCount > 0 || highCount > 0 || mediumCount > 0) {
                                def severityLevel = ""
                                if (criticalCount > 0) {
                                    severityLevel = "CRITICAL"
                                    echo """║ ⚠️  STATUS: CRITICAL vulnerabilities detected!
║     User approval required to push to ECR."""
                                } else if (highCount > 0) {
                                    severityLevel = "HIGH"
                                    echo """║ ⚠️  STATUS: HIGH vulnerabilities detected.
║     User approval required to push to ECR."""
                                } else {
                                    severityLevel = "MEDIUM"
                                    echo """║ ⚠️  STATUS: MEDIUM vulnerabilities detected.
║     User approval required to push to ECR."""
                                }
                                echo """╚═══════════════════════════════════════════════════════════════════╝"""
                                
                                try {
                                    timeout(time: 5, unit: 'MINUTES') {
                                        def userApproval = input(
                                            id: "trivy-approval-${serviceName}",
                                            message: "${severityLevel} vulnerabilities found in ${serviceName}! Push to ECR?",
                                            parameters: [
                                                choice(
                                                    name: 'PUSH_TO_ECR',
                                                    choices: ['No', 'Yes'],
                                                    description: "⚠️ ${criticalCount} CRITICAL, ${highCount} HIGH, ${mediumCount} MEDIUM vulnerabilities. Push to ECR?"
                                                )
                                            ]
                                        )
                                        
                                        if (userApproval == 'No') {
                                            shouldPushToECR = false
                                            echo "⛔ User declined to push ${serviceName} to ECR"
                                            echo "Cleaning up local image and skipping ${serviceName}..."
                                            sh "docker rmi ${localImageName} || true"
                                            abortedServices.add(serviceName)
                                            return
                                        } else {
                                            echo "✅ User approved to push ${serviceName} to ECR despite vulnerabilities"
                                        }
                                    }
                                } catch (org.jenkinsci.plugins.workflow.steps.FlowInterruptedException e) {
                                    echo "⛔ Timeout or user aborted approval for ${serviceName}"
                                    echo "Cleaning up local image and skipping ${serviceName}..."
                                    sh "docker rmi ${localImageName} || true"
                                    abortedServices.add(serviceName)
                                    return
                                }
                            } else {
                                echo """║ ✅ STATUS: No vulnerabilities detected!
║     Image approved for ECR push automatically."""
                                echo """╚═══════════════════════════════════════════════════════════════════╝"""
                            }
                            
                        } catch (Exception e) {
                            echo "⚠️  Trivy scan tool failed for ${serviceName}: ${e.message}"
                            echo "Aborting ${serviceName} as security cannot be verified"
                            sh "docker rmi ${localImageName} || true"
                            abortedServices.add(serviceName)
                            return
                        }
                        
                        // ECR Login and Push
                        echo "**********************************************"
                        echo "*** Step 4/8: ECR Login & Push ***************"
                        echo "**********************************************"
                        try {
                            sh """
                                # Assume the role to get temporary credentials
                                echo "Assuming role: ${rcUriExtractorRole}"
                                CREDS=\$(aws sts assume-role --role-arn ${rcUriExtractorRole} --role-session-name jenkins-ecr-push-${serviceName} --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)
                                
                                export AWS_ACCESS_KEY_ID=\$(echo "\$CREDS" | awk '{print \$1}')
                                export AWS_SECRET_ACCESS_KEY=\$(echo "\$CREDS" | awk '{print \$2}')
                                export AWS_SESSION_TOKEN=\$(echo "\$CREDS" | awk '{print \$3}')
                                export AWS_DEFAULT_REGION=${awsRegion}
                                
                                # Verify assumed role credentials
                                if ! aws sts get-caller-identity; then
                                    echo "Assumed role credentials are invalid"
                                    exit 1
                                fi
                                
                                # Login to ECR
                                if ! aws ecr get-login-password --region ${awsRegion} | docker login --username AWS --password-stdin ${ecrRepo}; then
                                    echo "ECR login failed"
                                    exit 1
                                fi
                                
                                echo "Successfully logged in to ECR"
                                
                                # Tag and push image
                                docker tag ${localImageName} ${ecrImageUri}
                                docker push ${ecrImageUri}
                                
                                echo "Successfully pushed image to ECR: ${ecrImageUri}"
                                
                                # Clean up local images
                                docker rmi ${localImageName} || true
                                docker rmi ${ecrImageUri} || true
                            """
                            
                            imageUri = ecrImageUri
                            echo "Image URI for deployment: ${imageUri}"
                            
                        } catch (Exception e) {
                            error "ECR push failed for ${serviceName}: ${e.message}"
                        }
                        
                        // Generate Terraform Variables
                        echo "**********************************************"
                        echo "*** Step 5/8: Generate Terraform Variables ***"
                        echo "**********************************************"
                        echo "Service: ${serviceName}"
                        
                        def tfvarsContent = """
# Auto-generated by Jenkins Build #${BUILD_NUMBER} for ${serviceName}
# Generated at: ${new Date()}

# Build Configuration
build              = "${BUILD_NUMBER}"
image_uri          = "${imageUri}"

# Service Configuration
ecs_service_name   = "${serviceName}"
ecs_cluster_name   = "${ecsCluster}"
ecs_cluster_id     = "arn:aws:ecs:${awsRegion}:${awsAccountId}:cluster/${ecsCluster}"

# AWS Configuration
region             = "${awsRegion}"
env                = "${serviceTagEnvironment}"
env_file           = "${envFile}"

# Task Resources
cpuSize            = ${cpuSize}
memorySize         = ${memorySize}
iam_task_role_arn  = "${taskRoleArn}"

# Ephemeral Storage
enable_ephemeral_storage   = ${ephemeralStorageEnabled}
ephemeral_storage_size_gib = ${ephemeralStorageSize}

# Environment File
use_env_file = ${useEnvFile}

# Autoscaling
enable_autoscaling     = ${autoscalingEnabled}
min_number_Instances   = ${minInstances}
max_number_Instances   = ${maxInstances}
threshold_num_messages = ${thresholdMessages}
sqs_name               = "${sqsName}"

# Network
sg_name            = "${securityGroup}"
subnet_names       = "${subnet}"

# Tags
tag_company        = "${tagCompany}"
tag_owner          = "${tagOwner}"
tag_system         = "${tagSystem}"
tag_environment    = "${serviceTagEnvironment}"
cost_app           = "${serviceTagCostApp}"
"""
                        
                        // Add ALB configuration if enabled
                        if (enableLoadBalancer == 'true') {
                            tfvarsContent += """
# ALB Configuration
enable_load_balancer              = true
alb_listener_arn                  = "${albListenerArn}"
alb_vpc_id                        = "${albVpcId}"
alb_host_header                   = "${albHostHeader}"
alb_container_port                = ${albContainerPort}
alb_target_port                   = ${albTargetPort}
alb_protocol                      = "${albProtocol}"
alb_health_check_grace_period     = ${albHealthCheckGracePeriod}
alb_health_check_path             = "${albHealthCheckPath}"
alb_health_check_interval         = ${albHealthCheckInterval}
alb_health_check_timeout          = ${albHealthCheckTimeout}
alb_health_check_healthy_threshold   = ${albHealthCheckHealthyThreshold}
alb_health_check_unhealthy_threshold = ${albHealthCheckUnhealthyThreshold}
alb_health_check_matcher          = "${albHealthCheckMatcher}"
"""
                        } else {
                            tfvarsContent += """
# ALB Configuration (disabled)
enable_load_balancer = false
"""
                        }
                        
                        writeFile(file: "${WORKSPACE}/${serviceName}.tfvars", text: tfvarsContent)
                        echo "Terraform variables file created"
                        sh "cat ${WORKSPACE}/${serviceName}.tfvars"
                        
                        // Terraform Checkout (from current workspace SCM)
                        echo "**********************************************"
                        echo "*** Step 6/8: Terraform Code Ready ***********"
                        echo "**********************************************"
                        echo "Using Terraform code from workspace SCM checkout"
                        
                        def tfPath = "${WORKSPACE}/${terraformBasePath}"
                        
                        // Terraform Init & Validate
                        echo "**********************************************"
                        echo "*** Step 7/8: Terraform Init & Validate ******"
                        echo "**********************************************"
                        echo "Service: ${serviceName}"
                        withCredentials([usernamePassword(
                            credentialsId: awsCredentialsId,
                            usernameVariable: 'AWS_ACCESS_KEY_ID',
                            passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                        )]) {
                            sh """
                                cd ${tfPath}
                                terraform init -upgrade \
                                    -backend-config="bucket=${terraformStateBucket}" \
                                    -backend-config="key=${terraformStateKeyPrefix}/${serviceName}.tfstate" \\
                                    -backend-config="region=${awsRegion}"
                                terraform validate
                            """
                        }
                        
                        // Terraform Plan
                        echo "**********************************************"
                        echo "*** Step 8/8: Terraform Plan *****************"
                        echo "**********************************************"
                        echo "Service: ${serviceName}"
                        
                        def hasChanges = false
                        withCredentials([usernamePassword(
                            credentialsId: awsCredentialsId,
                            usernameVariable: 'AWS_ACCESS_KEY_ID',
                            passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                        )]) {
                            echo ""
                            echo "╔═══════════════════════════════════════════════════════════════════╗"
                            echo "║                    TERRAFORM PLAN OUTPUT                          ║"
                            echo "╠═══════════════════════════════════════════════════════════════════╣"
                            echo "║ Service: ${serviceName}"
                            echo "╚═══════════════════════════════════════════════════════════════════╝"
                            echo ""
                            
                            // Run terraform plan and show output
                            // Use -detailed-exitcode to detect if changes exist
                            // Exit code 0 = no changes, 1 = error, 2 = changes detected
                            def planExitCode = sh(
                                script: """
                                    cd ${tfPath}
                                    terraform plan \\
                                        -var-file="${WORKSPACE}/${serviceName}.tfvars" \\
                                        -out=${serviceName}.tfplan \\
                                        -detailed-exitcode
                                    echo \$?
                                """,
                                returnStatus: true
                            )
                            
                            echo ""
                            echo "╔═══════════════════════════════════════════════════════════════════╗"
                            echo "║                  END TERRAFORM PLAN OUTPUT                        ║"
                            echo "╚═══════════════════════════════════════════════════════════════════╝"
                            echo ""
                            
                            if (planExitCode == 0) {
                                hasChanges = false
                                echo "╔═══════════════════════════════════════════════════════════════════╗"
                                echo "║          NO CHANGES DETECTED - INFRASTRUCTURE UP TO DATE          ║"
                                echo "╠═══════════════════════════════════════════════════════════════════╣"
                                echo "║ Service: ${serviceName}"
                                echo "║ Status: Infrastructure matches configuration"
                                echo "║ Action: Skipping approvals and deployment"
                                echo "╚═══════════════════════════════════════════════════════════════════╝"
                            } else if (planExitCode == 2) {
                                hasChanges = true
                                echo "╔═══════════════════════════════════════════════════════════════════╗"
                                echo "║              CHANGES DETECTED - APPROVAL REQUIRED                 ║"
                                echo "╠═══════════════════════════════════════════════════════════════════╣"
                                echo "║ Service: ${serviceName}"
                                echo "║ Status: Infrastructure changes pending"
                                echo "║ Action: Review the plan above before approving"
                                echo "╚═══════════════════════════════════════════════════════════════════╝"
                            } else {
                                error "Terraform plan failed with exit code ${planExitCode}"
                            }
                        }
                        
                        // Approve Deployment (only if changes detected)
                        if (hasChanges) {
                            echo "**********************************************"
                            echo "*** Terraform Approval & Deployment **********"
                            echo "**********************************************"
                            echo "Service: ${serviceName}"
                            if (!params.AUTO_APPROVE) {
                                def userInput = null
                                try {
                                    timeout(time: 5, unit: 'MINUTES') {
                                        userInput = input(
                                            id: "approve-${serviceName}",
                                            message: "Review the Terraform plan above. Deploy ${serviceName} to ${serviceTagEnvironment}?",
                                            parameters: [
                                                choice(
                                                    name: 'DEPLOY_CHOICE',
                                                    choices: ['no', 'yes'],
                                                    description: 'Approve deployment?'
                                                )
                                            ]
                                        )
                                    }
                                } catch (org.jenkinsci.plugins.workflow.steps.FlowInterruptedException e) {
                                    echo "⛔ Deployment of ${serviceName} aborted by user or timeout"
                                    echo "Skipping ${serviceName} and continuing with remaining services..."
                                    abortedServices.add(serviceName)
                                    return  // Skip this service, continue with next
                                }
                                
                                if (userInput != 'yes') {
                                    echo "⛔ User rejected deployment for ${serviceName}"
                                    echo "Skipping ${serviceName} and continuing with remaining services..."
                                    abortedServices.add(serviceName)
                                    return  // Skip this service, continue with next
                                }
                                echo "User approved - proceeding with ${serviceName} deployment"
                            }
                            
                            // Final Confirmation
                            echo "FINAL CONFIRMATION REQUIRED"
                            echo "About to apply Terraform changes for: ${serviceName}"
                            echo "Image URI: ${imageUri}"
                            echo "Environment: ${serviceTagEnvironment}"
                            
                            def finalInput = null
                            try {
                                timeout(time: 2, unit: 'MINUTES') {
                                    finalInput = input(
                                        id: "final-approve-${serviceName}",
                                        message: "FINAL STEP: Apply Terraform changes for ${serviceName}?",
                                        parameters: [
                                            choice(
                                                name: 'FINAL_CHOICE',
                                                choices: ['no', 'yes'],
                                                description: 'Final approval to apply changes?'
                                            )
                                        ]
                                    )
                                }
                            } catch (org.jenkinsci.plugins.workflow.steps.FlowInterruptedException e) {
                                echo "⛔ ABORT: Final confirmation rejected or timeout for ${serviceName}"
                                echo "Skipping ${serviceName} and continuing with remaining services..."
                                abortedServices.add(serviceName)
                                return  // Skip this service, continue with next
                            }
                            
                            if (finalInput != 'yes') {
                                echo "⛔ User rejected final confirmation for ${serviceName}"
                                echo "Skipping ${serviceName} and continuing with remaining services..."
                                abortedServices.add(serviceName)
                                return  // Skip this service, continue with next
                            }
                            echo "Final approval granted - Proceeding with Terraform Apply"
                            
                            // Terraform Apply
                            echo "Applying Terraform changes for ${serviceName}"
                            withCredentials([usernamePassword(
                                credentialsId: awsCredentialsId,
                                usernameVariable: 'AWS_ACCESS_KEY_ID',
                                passwordVariable: 'AWS_SECRET_ACCESS_KEY'
                            )]) {
                                try {
                                    sh """
                                        cd ${tfPath}
                                        terraform apply -auto-approve ${serviceName}.tfplan
                                    """
                                    echo "SUCCESS: ${serviceName} deployed successfully!"
                                    echo "  Image: ${imageUri}"
                                    echo "  Built from: ${gitRepo} (${gitBranch})"
                                    deployedServices.add(serviceName)
                                } catch (Exception e) {
                                    error "FAILED: ${serviceName} deployment failed: ${e.message}"
                                }
                            }
                        } else {
                            echo "**********************************************"
                            echo "*** Terraform: Skipped (No Changes) **********"
                            echo "**********************************************"
                            echo "Service: ${serviceName}"
                            echo "No infrastructure changes required - deployment skipped"
                            skippedServices.add(serviceName)
                        }
                        
                        echo "=================================================="
                        echo "Completed: ${serviceName}"
                        echo "=================================================="
                    }
                    
                    // Print deployment summary
                    echo ""
                    echo "╔═══════════════════════════════════════════════════════════════════╗"
                    echo "║                    DEPLOYMENT SUMMARY                             ║"
                    echo "╠═══════════════════════════════════════════════════════════════════╣"
                    echo "║ Total Services Processed: ${selectedServices.size()}"
                    echo "║ Build Number: ${BUILD_NUMBER}"
                    echo "║ Timestamp: ${new Date().format('yyyy-MM-dd HH:mm:ss')}"
                    echo "╠═══════════════════════════════════════════════════════════════════╣"
                    
                    if (deployedServices.size() > 0) {
                        echo "║ ✅ DEPLOYED (${deployedServices.size()} service${deployedServices.size() == 1 ? '' : 's'}):"
                        deployedServices.each { svc ->
                            echo "║    • ${svc}"
                        }
                    } else {
                        echo "║ ✅ DEPLOYED: None"
                    }
                    
                    echo "║"
                    
                    if (skippedServices.size() > 0) {
                        echo "║ ⏭️  SKIPPED - No Changes (${skippedServices.size()} service${skippedServices.size() == 1 ? '' : 's'}):"
                        skippedServices.each { svc ->
                            echo "║    • ${svc}"
                        }
                    } else {
                        echo "║ ⏭️  SKIPPED: None"
                    }
                    
                    echo "║"
                    
                    if (abortedServices.size() > 0) {
                        echo "║ ⛔ ABORTED - Security/User Decision (${abortedServices.size()} service${abortedServices.size() == 1 ? '' : 's'}):"
                        abortedServices.each { svc ->
                            echo "║    • ${svc}"
                        }
                    } else {
                        echo "║ ⛔ ABORTED: None"
                    }
                    
                    echo "╠═══════════════════════════════════════════════════════════════════╣"
                    if (deployedServices.size() == selectedServices.size()) {
                        echo "║ STATUS: All services deployed successfully ✅"
                    } else if (skippedServices.size() == selectedServices.size()) {
                        echo "║ STATUS: All services up-to-date (no changes needed) ✅"
                    } else if (abortedServices.size() > 0 && deployedServices.size() == 0 && skippedServices.size() == 0) {
                        echo "║ STATUS: All services aborted ⛔"
                        currentBuild.result = 'ABORTED'
                    } else if (abortedServices.size() > 0) {
                        echo "║ STATUS: Partial completion - some aborted ⚠️"
                        currentBuild.result = 'UNSTABLE'
                    } else {
                        echo "║ STATUS: Mixed - some deployed, some skipped ✅"
                    }
                    echo "╚═══════════════════════════════════════════════════════════════════╝"
                    echo ""
                }
            }
        }
    }

    post {
            success {
                script {
                    echo "=========================================="
                    echo "BUILD SUCCESSFUL - Cleaning workspace"
                    echo "=========================================="
                    try {
                        // Clean all workspace artifacts after successful deployment
                        cleanWs(
                            cleanWhenNotBuilt: false,
                            deleteDirs: true,
                            disableDeferredWipeout: true,
                            notFailBuild: true,
                            patterns: [
                                [pattern: '**/*.tfvars', type: 'INCLUDE'],
                                [pattern: '**/*.tfplan', type: 'INCLUDE'],
                                [pattern: '**/terraform-*/', type: 'INCLUDE'],
                                [pattern: '**/sourceCode-*/', type: 'INCLUDE'],
                                [pattern: '**/.terraform/', type: 'INCLUDE'],
                                [pattern: '**/.terraform.lock.hcl', type: 'INCLUDE']
                            ]
                        )
                        echo "Workspace cleaned successfully"
                    } catch (Exception e) {
                        echo "Warning: Workspace cleanup failed: ${e.message}"
                    }
                }
            }
            
            failure {
                script {
                    echo "=========================================="
                    echo "BUILD FAILED - Preserving artifacts for debugging"
                    echo "=========================================="
                    try {
                        def selectedServices = params.TARGET_FUNCTION.split(',')
                        
                        echo "Generated tfvars files for this build:"
                        selectedServices.each { serviceName ->
                            serviceName = serviceName.trim()
                            def tfvarsFile = "${WORKSPACE}/${serviceName}.tfvars"
                            def terraformDir = "${WORKSPACE}/terraform-${serviceName}"
                            
                            if (fileExists(tfvarsFile)) {
                                echo "  - ${tfvarsFile}"
                            }
                            if (fileExists(terraformDir)) {
                                echo "  - Terraform directory: ${terraformDir}"
                            }
                        }
                        
                        echo "\nArtifacts preserved in: ${WORKSPACE}"
                        echo "Note: Manual cleanup may be required"
                    } catch (Exception e) {
                        echo "Warning: Failed to list artifacts: ${e.message}"
                    }
                }
            }
            
            always {
                script {
                    try {
                        // Clean up any Terraform state locks that might be stuck
                        def selectedServices = params.TARGET_FUNCTION.split(',')
                        def basePath = env.TERRAFORM_BASE_PATH
                        
                        selectedServices.each { serviceName ->
                            serviceName = serviceName.trim()
                            try {
                                def tfPath = "${WORKSPACE}/${basePath}"
                                if (fileExists(tfPath)) {
                                    sh """
                                        cd ${tfPath}
                                        if [ -f .terraform.tfstate.lock.info ]; then
                                            echo "Removing stale Terraform lock for ${serviceName}"
                                            rm -f .terraform.tfstate.lock.info
                                        fi
                                    """ 
                                }
                            } catch (Exception e) {
                                echo "Warning: Could not clean Terraform locks for ${serviceName}: ${e.message}"
                            }
                        }
                    } catch (Exception e) {
                        echo "Warning: Lock cleanup failed: ${e.message}"
                    }
                    
                    // Clean workspace thoroughly
                    try {
                        if (fileExists(env.WORKSPACE)) {
                            echo "Cleaning up workspace: ${env.WORKSPACE}"
                            
                            // First approach: Delete all files and directories in the workspace
                            deleteDir()
                            
                            // Second approach: Use cleanWs for more advanced cleanup with patterns
                            cleanWs(cleanWhenNotBuilt: false,
                                    deleteDirs: true,
                                    disableDeferredWipeout: true,
                                    notFailBuild: true,
                                    patterns: [[pattern: '.gitignore', type: 'INCLUDE'],
                                              [pattern: '.propsfile', type: 'EXCLUDE']])
                            
                            echo "Workspace cleaned successfully"
                        } else {
                            echo "Workspace directory does not exist or already cleaned."
                        }
                    } catch (Exception e) {
                        // Log the error but do not fail the build
                        echo "Error during workspace cleanup: ${e.message}"
                    }
                    
                    // Final summary
                    echo ""
                    echo "=========================================="
                    echo "Pipeline completed at: ${new Date()}"
                    echo "Build Number: ${BUILD_NUMBER}"
                    echo "Build Status: ${currentBuild.result ?: 'SUCCESS'}"
                    echo "=========================================="
                }
            }
        }


}
