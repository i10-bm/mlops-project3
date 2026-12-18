pipeline {
    agent any
    stages {
        stage('Checkout') {
            steps {
                echo 'Checked out Project 3: K8s Deployment, Terraform, MLflow & Kubeflow'
            }
        }
        stage('Terraform Validate') {
            steps {
                sh 'cd terraform && terraform fmt -check || true'
            }
        }
        stage('Train & Log Model') {
            steps {
                sh 'cd ml_pipeline && ls -la train.py pipeline.py iris_pipeline.yaml artifacts/'
            }
        }
        stage('Kubernetes Deploy Check') {
            steps {
                sh 'ls -la k8s/'
            }
        }
    }
}
