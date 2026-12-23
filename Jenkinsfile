// The agent needs python3 (3.14), terraform, docker, kubectl and minikube,
// and a kubeconfig pointing at the running Minikube cluster.
pipeline {
    agent any
    environment {
        IMAGE_TAG = "build-${env.BUILD_NUMBER}"
    }
    stages {
        stage('Setup') {
            steps { sh 'scripts/ci.sh setup' }
        }
        stage('Terraform Validate') {
            steps { sh 'scripts/ci.sh terraform_check' }
        }
        stage('Train & Register Model') {
            steps { sh 'scripts/ci.sh train' }
        }
        stage('Kubeflow Pipeline') {
            steps { sh 'scripts/ci.sh pipeline' }
        }
        stage('Promote to Production') {
            steps { sh 'scripts/ci.sh promote' }
        }
        stage('Build Serving Image') {
            steps { sh 'scripts/ci.sh build' }
        }
        stage('Deploy to Kubernetes') {
            steps { sh 'scripts/ci.sh deploy' }
        }
        stage('Smoke Test') {
            steps { sh 'scripts/ci.sh smoke_test' }
        }
    }
    post {
        success {
            archiveArtifacts artifacts: 'ml_pipeline/artifacts/*, ml_pipeline/iris_pipeline.yaml'
        }
    }
}
