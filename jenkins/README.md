# Jenkins y SonarQube locales

Jenkins ejecuta el `Jenkinsfile` de la raíz: prueba el código, lo analiza en SonarQube, construye las imágenes Docker y las publica en DockerHub.

## Levantar los servicios

Hace falta Docker.

```bash
cd jenkins
docker compose up -d --build
```

Abre http://localhost:8081.

SonarQube queda en http://localhost:9000. La primera vez entra con `admin` / `admin` y cambia la contraseña. En *My Account → Security* genera un token.

Clave inicial de administrador:

```bash
docker exec jenkins-local cat /var/jenkins_home/secrets/initialAdminPassword
```

En el asistente elige **Install suggested plugins** y crea el usuario administrador.

## Credenciales de DockerHub

1. En DockerHub crea un token en *Account Settings → Security → New Access Token*.
2. En Jenkins ve a *Manage Jenkins → Credentials → System → Global → Add Credentials*.
3. Tipo **Username with password**, usuario de DockerHub, el token como contraseña, ID `dockerhub-credentials`.
4. Otra credencial, tipo **Secret text**, con el token de SonarQube. ID `sonar-token`.
5. Otra credencial, tipo **SSH Username with private key**. Usuario `ec2-user`, la clave privada de la EC2, ID `ec2-ssh`. Esa clave no se commitea.

## Crear el job

1. *New Item* → nombre `pipeline-ci-cd` → **Pipeline** (o *Multibranch Pipeline*).
2. En *Pipeline* elige **Pipeline script from SCM** → Git → URL del repositorio, rama `main`, Script Path `Jenkinsfile`.
3. Guarda y pulsa **Build with Parameters**. Indica tu usuario de DockerHub en `DOCKERHUB_USER`.

## Stages

| Stage | Qué hace |
|---|---|
| Clonar repositorio | `checkout scm` y calcula la versión de imagen (hash corto del commit) |
| Probar | Tests del backend con cobertura y build del frontend |
| Sonar | `sonar-scanner` contra `http://sonarqube:9000` y espera el quality gate |
| Construir imágenes Docker | `docker build` del backend y del frontend en paralelo |
| Publicar en DockerHub | `docker login` y `docker push` de ambas imágenes. Solo `main`, y solo si `DOCKERHUB_USER` no es `tu-usuario-dockerhub` |
| Desplegar | En `main`, corre `deploy/ec2.sh`: entra por SSH a la EC2, actualiza el repositorio y vuelve a levantar el tablero y Prometheus |

Con el usuario de Docker Hub por defecto, Jenkins no publica. El despliegue sí corre en `main`, porque la EC2 construye desde el código y no desde Docker Hub.

En GitHub Actions el análisis corre si el repositorio tiene el secret `SONAR_TOKEN`. Para SonarQube Cloud agrega también `SONAR_ORGANIZATION`. Para un SonarQube propio, `SONAR_HOST_URL`. Sin ese token el job avisa y sigue, porque el análisis del laboratorio es el de esta carpeta.
