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
- **Docker Hub** guarda las imágenes versionadas con el hash del commit. El usuario se indica en el parámetro `DOCKERHUB_USER` al lanzar el job. Sin un usuario real, ese stage se omite y el despliegue sigue, porque la EC2 construye desde el repositorio.
- **Prometheus** recoge métricas del host y prueba si el tablero y Grafana responden. Escucha solo en `127.0.0.1` de la EC2.
- **Grafana** muestra esas métricas y avisa si el tablero se cae o si el disco raíz baja del 20 % libre.

## Pipeline

| Etapa | Dónde | Para qué |
|---|---|---|
| Backend, frontend y validación de imágenes | GitHub Actions | Se dispara solo en cada push y pull request |
| Clonar, probar, Sonar, construir | Jenkins | Prepara el artefacto y corta si la calidad no pasa |
| Publicar en Docker Hub | Jenkins, solo `main` | Sube `pipeline-api` y `pipeline-web` cuando `DOCKERHUB_USER` ya no es el valor por defecto |
| Desplegar | Jenkins, solo `main` | Por SSH hace `git pull` y vuelve a levantar el tablero y Prometheus en la EC2 |

Con `DOCKERHUB_USER` en `tu-usuario-dockerhub`, Jenkins no publica. El despliegue no usa esas imágenes: entra a `54.174.78.205` con la credencial `ec2-ssh` y corre `deploy/ec2.sh`. La clave privada no está en el repositorio.

## Evidencias

Corrida verde de CI, en `main`, commit `f11f586`, 52 segundos: https://github.com/angeeelvega/pipeline-ci-cd/actions/runs/46294873861

Pasaron Backend (build + tests), Frontend (build) y Validar imágenes Docker. El job de SonarQube también terminó en verde: en GitHub el análisis corre cuando existe el secret `SONAR_TOKEN`. El del laboratorio corre en Jenkins, contra http://localhost:9000.

![Corrida verde de GitHub Actions](docs/ci-actions.png)

Corrida #2 de Jenkins, en verde, sobre el commit `dcf4073`. Pasaron clonar, probar, Sonar y la construcción de las dos imágenes. En esa corrida Publicar y Desplegar se omitieron porque el usuario de Docker Hub seguía siendo el de ejemplo. Desde el commit que agrega `deploy/ec2.sh`, Desplegar corre en `main` aunque no haya usuario de Docker Hub.

![Corrida 2 de Jenkins](docs/jenkins-run.png)

Quality gate de SonarQube en Passed, después del análisis que lanzó Jenkins.

![Quality gate de SonarQube](docs/sonar-quality-gate.png)

## Análisis de SonarQube

El quality gate pasó. Eso dice que el código nuevo no rompe la política por defecto, no que el proyecto esté limpio. En el código completo Sonar dejó:

- Seguridad: 0 issues abiertos, nota A.
- Confiabilidad: 7 issues, nota C. Es el grupo que más conviene mirar después de los hotspots, porque son fallos posibles, no solo estilo.
- Mantenibilidad: 21 issues, nota A. No bloquean el gate. Se pueden ir limpiando sin frenar el pipeline.
- Cobertura: 46.3 % sobre 601 líneas. Los 5 tests cubren el flujo principal y dejan fuera ramas de `board.ts` y `app.ts`.
- Duplicación: 7.4 %. No es el primer problema.
- Security hotspots: 3, nota E. Son la peor nota del análisis y el primer lugar donde revisar, porque el gate de código nuevo no los muestra con la misma fuerza que el código completo.

Recomendación: revisar los 3 hotspots, después los 7 issues de confiabilidad, y recién ahí subir la cobertura de `board.ts` y `app.ts`. La duplicación puede esperar.

## Monitoreo

En la EC2, `monitoring/docker-compose.yml` levanta Prometheus, node exporter y blackbox. Los tres escuchan en `127.0.0.1`. Grafana, que ya estaba en el puerto 3000, usa esa fuente.

Tablero: http://ec2-54-174-78-205.compute-1.amazonaws.com:3000/d/pipeline-ci-cd/pipeline-ci-cd

Hay dos alertas, en la carpeta `pipeline-ci-cd`:

- **Tablero caído**, si `/health` deja de responder durante 1 minuto.
- **Disco libre bajo**, si el disco raíz queda por debajo del 20 % durante 5 minutos.

El tablero de la aplicación ya corre dentro de la EC2. Desde internet el puerto 8080 sigue cerrado en el security group, así que la URL pública del tablero aparece cuando quien administra AWS abre ese puerto. Grafana no depende de eso.

## Reflexión

Separar GitHub Actions y Jenkins evitó mezclar dos preguntas distintas. Actions responde “¿este cambio compila y pasa los tests?” en cada pull request, sin una máquina encendida. Jenkins responde “¿lo analizamos, lo empaquetamos y lo dejamos corriendo?”. Juntarlos en un solo sitio habría hecho que el pull request dependiera de Sonar y de la EC2, y que el despliegue dependiera de GitHub.

Sonar quedó antes de publicar a propósito. Un gate que corre después del push llega tarde. El resultado también enseña el límite del gate: pasó con cobertura del 46 % y tres hotspots en nota E, porque la política por defecto mira sobre todo el código nuevo. Por eso el análisis de arriba no se queda en el “Passed” de la captura.

Prometheus no está dentro de la aplicación. El tablero no exporta métricas de negocio, y inventarlas para la entrega no habría dicho nada del servidor. Lo que importa ahora es si el proceso responde, si la máquina tiene CPU, memoria y disco, y si alguien se entera cuando eso falla. Las dos alertas cubren el fallo más visible (el health) y el que se llena en silencio (el disco).

El despliegue no espera a Docker Hub. Publicar imágenes es útil cuando hay un registro del equipo, y todavía no lo hay. Construir en la EC2 desde el mismo commit deja el pipeline completo sin inventar un usuario de Docker Hub. El hueco que queda no es de código: el security group no deja entrar al puerto 8080, y eso solo se cambia desde la consola de AWS.
