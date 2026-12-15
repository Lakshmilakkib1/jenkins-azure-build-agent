pipeline {
    agent { label 'built-in' }
    parameters {
        choice(name: 'ACTION', choices: ['plan', 'apply', 'destroy'], description: 'Manage only the new agent VM')
    }
    options {
        disableConcurrentBuilds()
        timestamps()
    }
    environment {
        TF_IN_AUTOMATION = 'true'
        TF_INPUT = 'false'
    }
    stages {
        stage('Initialize') {
            steps {
                script { env.OPERATION = params.ACTION ?: 'plan' }
                echo "Selected action: ${env.OPERATION}"
                dir('terraform') {
                    sh '''
                        test -s agent.pub
                        test -s agent.auto.tfvars.json
                        rm -f tfplan
                        terraform version
                        terraform init -input=false -no-color
                        terraform validate -no-color
                    '''
                }
            }
        }
        stage('Plan') {
            environment {
                ARM_CLIENT_ID = credentials('agent-azure-client-id')
                ARM_CLIENT_SECRET = credentials('agent-azure-client-secret')
                ARM_TENANT_ID = credentials('agent-azure-tenant-id')
                ARM_SUBSCRIPTION_ID = credentials('agent-azure-subscription-id')
            }
            steps {
                dir('terraform') {
                    script {
                        if (env.OPERATION == 'destroy') {
                            sh 'terraform plan -destroy -input=false -no-color -out=tfplan'
                        } else if (env.OPERATION == 'apply') {
                            sh 'terraform plan -input=false -no-color -out=tfplan'
                        } else {
                            sh 'terraform plan -input=false -no-color'
                        }
                    }
                }
            }
        }
        stage('Approval') {
            when { expression { env.OPERATION in ['apply', 'destroy'] } }
            steps {
                timeout(time: 15, unit: 'MINUTES') {
                    input message: "Approve ${env.OPERATION} for the agent only? Review the console plan.", ok: 'Approve', submitter: 'jenkinstest'
                }
            }
        }
        stage('Execute approved plan') {
            when { expression { env.OPERATION in ['apply', 'destroy'] } }
            environment {
                ARM_CLIENT_ID = credentials('agent-azure-client-id')
                ARM_CLIENT_SECRET = credentials('agent-azure-client-secret')
                ARM_TENANT_ID = credentials('agent-azure-tenant-id')
                ARM_SUBSCRIPTION_ID = credentials('agent-azure-subscription-id')
            }
            steps {
                dir('terraform') {
                    sh 'terraform apply -input=false -no-color tfplan'
                }
            }
        }
        stage('Show agent details') {
            when { expression { env.OPERATION == 'apply' } }
            steps {
                dir('terraform') { sh 'terraform output -no-color' }
                echo 'VM provisioned. Verify cloud-init and power state in Azure before connecting the agent.'
            }
        }
    }
    post {
        always { dir('terraform') { sh 'rm -f tfplan' } }
        success { echo 'Terraform operation succeeded.' }
        failure { echo 'Terraform failed; review console output and state before retrying.' }
        aborted { echo 'Build aborted; check whether execution had already started.' }
    }
}
