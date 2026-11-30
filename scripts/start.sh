#!/usr/bin/env bash

set -e

cd "$(dirname "$0")/.."

if [ ! -f .env ] || [ ! -f mosquitto/passwd ]; then
    echo "Missing configuration."
    echo "Run ./scripts/setup.sh first."
    exit 1
fi

echo "Starting WattWatch..."

docker compose config --quiet
docker compose up -d --build
docker compose ps

echo ""
echo "WattWatch is available at:"
echo "http://localhost:8080"