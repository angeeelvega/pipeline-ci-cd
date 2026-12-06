#!/bin/sh
# Crea la fuente Prometheus, el tablero y las alertas.
# GRAFANA_URL, GRAFANA_USER y GRAFANA_PASSWORD vienen del entorno, no del repo.
set -eu

: "${GRAFANA_URL:?Falta GRAFANA_URL}"
: "${GRAFANA_USER:?Falta GRAFANA_USER}"
: "${GRAFANA_PASSWORD:?Falta GRAFANA_PASSWORD}"

DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
AUTH="$GRAFANA_USER:$GRAFANA_PASSWORD"

post() {
  path=$1
  body=$2
  code=$(curl -s -o /tmp/grafana-apply.json -w "%{http_code}" \
    -u "$AUTH" -H "Content-Type: application/json" -H "X-Disable-Provenance: true" \
    -X POST "$GRAFANA_URL$path" --data-binary "$body")
  if [ "$code" != "200" ] && [ "$code" != "201" ] && [ "$code" != "202" ] && [ "$code" != "409" ]; then
    echo "POST $path falló con $code" >&2
    cat /tmp/grafana-apply.json >&2
    exit 1
  fi
  echo "POST $path $code"
}

post /api/datasources '{
  "name": "Prometheus",
  "type": "prometheus",
  "uid": "prometheus",
  "url": "http://127.0.0.1:9090",
  "access": "proxy",
  "isDefault": true
}'

post /api/dashboards/db "@$DIR/dashboard.json"

post /api/folders '{
  "uid": "pipeline-ci-cd-alerts",
  "title": "pipeline-ci-cd"
}'

rule() {
  file=$1
  uid=$(sed -n 's/.*"uid"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$file" | head -n 1)
  code=$(curl -s -o /tmp/grafana-apply.json -w "%{http_code}" \
    -u "$AUTH" -H "Content-Type: application/json" -H "X-Disable-Provenance: true" \
    -X POST "$GRAFANA_URL/api/v1/provisioning/alert-rules" --data-binary "@$file")
  if [ "$code" = "200" ] || [ "$code" = "201" ] || [ "$code" = "202" ]; then
    echo "POST alert $uid $code"
    return
  fi
  code=$(curl -s -o /tmp/grafana-apply.json -w "%{http_code}" \
    -u "$AUTH" -H "Content-Type: application/json" -H "X-Disable-Provenance: true" \
    -X PUT "$GRAFANA_URL/api/v1/provisioning/alert-rules/$uid" --data-binary "@$file")
  if [ "$code" != "200" ] && [ "$code" != "201" ] && [ "$code" != "202" ]; then
    echo "Alerta $uid falló con $code" >&2
    cat /tmp/grafana-apply.json >&2
    exit 1
  fi
  echo "PUT alert $uid $code"
}

rule "$DIR/alert-tablero.json"
rule "$DIR/alert-disco.json"
