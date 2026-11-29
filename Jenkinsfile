// Pipeline: prueba, analiza en SonarQube, construye, publica en Docker Hub
// y deja explícito el despliegue en la nube, que el equipo monta después.
// Requisitos en Jenkins:
//   - Credencial tipo "Username with password" con ID: dockerhub-credentials
//     (usuario de DockerHub + token de acceso).
//   - Credencial tipo "Secret text" con ID: sonar-token (token de SonarQube).
//   - SonarQube accesible en http://sonarqube:9000 (ver jenkins/README.md).
//   - El agente debe tener el cliente Docker y acceso al daemon (ver jenkins/README.md).
pipeline {
    agent any

    parameters {
        string(
            name: 'DOCKERHUB_USER',
            defaultValue: 'tu-usuario-dockerhub',
            description: 'Usuario de Docker Hub. Con el valor por defecto no se publica ni se despliega.'
        )
    }

    environment {
        REGISTRY_CREDENTIALS = 'dockerhub-credentials'
        API_IMAGE            = "${params.DOCKERHUB_USER}/pipeline-api"
        WEB_IMAGE            = "${params.DOCKERHUB_USER}/pipeline-web"
    }

    options {
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
        disableConcurrentBuilds()
    }

    stages {
        stage('Clonar repositorio') {
            steps {
                // El pipeline parte del mismo commit que disparó el job.
                checkout scm
                script {
                    env.IMAGE_TAG = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                }
                echo "Versión de imagen: ${env.IMAGE_TAG}"
            }
        }

        stage('Probar') {
            steps {
                // Si los tests o el build fallan, no tiene sentido analizar ni publicar.
                sh 'cd backend && npm ci && npm test'
                sh 'cd frontend && npm ci && npm run build'
            }
        }

        stage('Sonar') {
            steps {
                // El quality gate frena la publicación cuando el análisis no pasa.
                withCredentials([string(credentialsId: 'sonar-token', variable: 'SONAR_TOKEN')]) {
                    sh 'sonar-scanner -Dsonar.host.url=http://sonarqube:9000 -Dsonar.qualitygate.wait=true'
                }
            }
        }

        stage('Construir imágenes Docker') {
            // La imagen es lo que después se publica y se va a desplegar.
            parallel {
                stage('Backend') {
                    steps {
                        sh 'docker build -t ${API_IMAGE}:${IMAGE_TAG} -t ${API_IMAGE}:latest ./backend'
                    }
                }
                stage('Frontend') {
                    steps {
                        sh 'docker build -t ${WEB_IMAGE}:${IMAGE_TAG} -t ${WEB_IMAGE}:latest ./frontend'
                    }
                }
            }
        }

        stage('Publicar en DockerHub') {
            // Solo main publica, y solo cuando el job trae un usuario real de Docker Hub.
            when {
                allOf {
                    anyOf {
                        branch 'main'
                        expression { env.BRANCH_NAME == null }
                    }
                    expression { return params.DOCKERHUB_USER != 'tu-usuario-dockerhub' }
                }
            }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: env.REGISTRY_CREDENTIALS,
                    usernameVariable: 'REGISTRY_USER',
                    passwordVariable: 'REGISTRY_TOKEN'
                )]) {
                    sh 'echo "$REGISTRY_TOKEN" | docker login -u "$REGISTRY_USER" --password-stdin'
                    sh '''
                        docker push ${API_IMAGE}:${IMAGE_TAG}
                        docker push ${API_IMAGE}:latest
                        docker push ${WEB_IMAGE}:${IMAGE_TAG}
                        docker push ${WEB_IMAGE}:latest
                    '''
                }
            }
        }

        stage('Desplegar') {
            // El despliegue en la nube lo monta el equipo sobre las imágenes ya publicadas.
            // Hasta que exista el servidor, el stage deja dicho qué imagen se va a levantar
            // y no intenta conectar con un host que todavía no está.
            when {
                allOf {
                    anyOf {
                        branch 'main'
                        expression { env.BRANCH_NAME == null }
                    }
                    expression { return params.DOCKERHUB_USER != 'tu-usuario-dockerhub' }
                }
            }
            steps {
                echo "Pendiente de despliegue en la nube: ${env.API_IMAGE}:${env.IMAGE_TAG} y ${env.WEB_IMAGE}:${env.IMAGE_TAG}."
            }
        }
    }

    post {
        always {
            sh 'docker logout || true'
        }
        success {
            echo "Pipeline correcto. Imágenes: ${env.API_IMAGE}:${env.IMAGE_TAG} y ${env.WEB_IMAGE}:${env.IMAGE_TAG}"
        }
        failure {
            echo 'El pipeline falló. Revisa el log del stage que quedó en rojo.'
        }
    }
}
