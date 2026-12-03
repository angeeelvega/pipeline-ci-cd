# pipeline-ci-cd

[![CI](https://github.com/angeeelvega/pipeline-ci-cd/actions/workflows/ci.yml/badge.svg)](https://github.com/angeeelvega/pipeline-ci-cd/actions/workflows/ci.yml)

Tablero de issues con un front en React y una API en Node. Se puede entrar, ver el tablero, arrastrar un issue de estado, abrirlo y cambiar título, descripción, etiquetas, prioridad, responsable y comentarios.

## Ejecutar

Hace falta Docker.

```bash
docker compose up --build
```

Abre http://localhost:8080.

Entra con `angel@pipeline.dev`, `cristian@pipeline.dev` o `camilo@pipeline.dev`. La contraseña es `pipeline`.

La API responde en http://localhost:4000/health.

Para detenerlo: `docker compose down`.

## Sin Docker

Hace falta Node 22.

```bash
cd backend && npm install && npm test && npm run dev
cd frontend && npm install && npm run dev
```

El front queda en http://localhost:5173.

## Jenkins y Sonar

```bash
cd jenkins
docker compose up -d --build
```

Jenkins queda en http://localhost:8081 y SonarQube en http://localhost:9000. La primera vez entra a SonarQube con `admin` / `admin`. Los pasos del job están en `jenkins/README.md`.

## Herramientas

Cada herramienta cubre una parte del flujo y no reemplaza a las otras.

- **GitHub Actions** integra en cada push y en cada pull request a `main`. Corre los tests, el build y la construcción de las imágenes sin esperar a que alguien abra Jenkins.
- **Jenkins** es el pipeline de entrega. Encadena prueba, análisis, construcción, publicación y el stage de despliegue.
- **Docker** es lo que se construye y lo que se va a desplegar. La misma imagen del tablero corre en local y, después, en el servidor.
- **SonarQube** pone el quality gate entre las pruebas y la publicación. Si el análisis no pasa, Jenkins no publica.
- **Docker Hub** guarda las imágenes versionadas con el hash del commit. El stage de despliegue usa esas imágenes. El usuario se indica en el parámetro `DOCKERHUB_USER` al lanzar el job.

## Pipeline

| Etapa | Dónde | Para qué |
|---|---|---|
| Backend, frontend y validación de imágenes | GitHub Actions | Se dispara solo en cada push y pull request |
| Clonar, probar, Sonar, construir | Jenkins | Prepara el artefacto y corta si la calidad no pasa |
| Publicar en Docker Hub | Jenkins, solo `main` | Sube `pipeline-api` y `pipeline-web` cuando `DOCKERHUB_USER` ya no es el valor por defecto |
| Desplegar | Jenkins | Queda escrito en el `Jenkinsfile`. Levantar el servidor en la nube es el paso que sigue el equipo |

Con `DOCKERHUB_USER` en `tu-usuario-dockerhub`, Jenkins construye y no publica ni despliega. Así el pipeline no empuja imágenes a un usuario que no existe.

## Evidencias

Corrida verde de CI, en `main`, commit `f11f586`, 52 segundos: https://github.com/angeeelvega/pipeline-ci-cd/actions/runs/46294873861

Pasaron Backend (build + tests), Frontend (build) y Validar imágenes Docker. El job de SonarQube también terminó en verde: en GitHub el análisis corre cuando existe el secret `SONAR_TOKEN`. El del laboratorio corre en Jenkins, contra http://localhost:9000.

![Corrida verde de GitHub Actions](docs/ci-actions.png)

Corrida #2 de Jenkins, en verde, sobre el commit `dcf4073`. Pasaron clonar, probar, Sonar y la construcción de las dos imágenes. Publicar y Desplegar se omiten mientras `DOCKERHUB_USER` siga en `tu-usuario-dockerhub`.

![Corrida 2 de Jenkins](docs/jenkins-run.png)

Quality gate de SonarQube en Passed, después del análisis que lanzó Jenkins.

![Quality gate de SonarQube](docs/sonar-quality-gate.png)

Estos dos enlaces se completan cuando el equipo publique y despliegue:

- Imágenes en Docker Hub: pendiente del usuario real en `DOCKERHUB_USER`.
- URL del tablero en la nube: pendiente del stage `Desplegar`.
