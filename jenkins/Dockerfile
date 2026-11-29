# Jenkins local para el laboratorio: LTS, cliente Docker, Node y SonarScanner.
FROM jenkins/jenkins:lts

USER root

ARG NODE_VERSION=22.23.5
ARG SONAR_SCANNER_VERSION=8.5.0.16571

RUN apt-get update \
    && apt-get install -y --no-install-recommends docker.io curl ca-certificates xz-utils unzip \
    && rm -rf /var/lib/apt/lists/* \
    && arch="$(dpkg --print-architecture)" \
    && case "$arch" in \
         amd64) node_arch=x64 ;; \
         arm64) node_arch=arm64 ;; \
         *) echo "arquitectura no soportada: $arch" && exit 1 ;; \
       esac \
    && curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.xz" \
         | tar -xJ -C /usr/local --strip-components=1 \
    && curl -fsSL -o /tmp/sonar-scanner.zip "https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-${SONAR_SCANNER_VERSION}.zip" \
    && unzip -q /tmp/sonar-scanner.zip -d /opt \
    && ln -s /opt/sonar-scanner-*/bin/sonar-scanner /usr/local/bin/sonar-scanner \
    && rm /tmp/sonar-scanner.zip

# Se ejecuta como root para poder usar el socket de Docker del host (solo para uso local/laboratorio).
