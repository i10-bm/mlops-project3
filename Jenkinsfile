// Every stage runs the matching function in scripts/ci.sh.
// Works on a Linux agent, or on a Windows agent through WSL (distribution "Ubuntu").
// The Project 3 cluster must already have been created with `scripts/ci.sh cluster`.
def ci(String stage) {
    if (isUnix()) {
        sh "bash scripts/ci.sh ${stage}"
    } else {
        bat "wsl -d Ubuntu --cd \"%WORKSPACE%\" -- env IMAGE_TAG=%IMAGE_TAG% bash scripts/ci.sh ${stage}"
    }
}

pipeline {
    agent any
    options {
        disableConcurrentBuilds()
        timeout(time: 60, unit: 'MINUTES')
    }
    environment {
        IMAGE_TAG = "build-${env.BUILD_NUMBER}"
    }
    stages {
        stage('Setup')                 { steps { script { ci('setup') } } }
        stage('Start Cluster')         { steps { script { ci('start_cluster') } } }
        stage('Terraform Validate')    { steps { script { ci('terraform_check') } } }
        stage('Train & Register')      { steps { script { ci('train') } } }
        stage('Promote to Production') { steps { script { ci('promote') } } }
        stage('Build Images')          { steps { script { ci('build') } } }
        stage('Kubeflow Server')       { steps { script { ci('kubeflow') } } }
        stage('Kubeflow Pipeline')     { steps { script { ci('pipeline') } } }
        stage('Deploy to Kubernetes')  { steps { script { ci('deploy') } } }
        stage('Smoke Test')            { steps { script { ci('smoke_test') } } }
    }
    post {
        success {
            archiveArtifacts artifacts: 'ml_pipeline/artifacts/*, ml_pipeline/iris_pipeline.yaml'
        }
    }
}
