#!/usr/bin/env bash

set -e

cd "$(dirname "$0")/.."

echo "Setting up WattWatch..."

if ! docker info >/dev/null 2>&1; then
    echo "Error: Please start Docker Desktop first."
    exit 1
fi

if [ ! -f .env ]; then
    cp .env.example .env
    chmod 600 .env
    echo "Created .env from .env.example"
else
    echo ".env already exists."
fi

if [ ! -f mosquitto/passwd ]; then

    echo "Create the simulator MQTT password:"

    docker run --rm -it \
        -v "$PWD/mosquitto:/setup" \
        --entrypoint mosquitto_passwd \
        eclipse-mosquitto:2 \
        -c /setup/passwd simulator

    echo "Create the dashboard MQTT password:"

    docker run --rm -it \
        -v "$PWD/mosquitto:/setup" \
        --entrypoint mosquitto_passwd \
        eclipse-mosquitto:2 \
        /setup/passwd dashboard

    chmod 644 mosquitto/passwd

else
    echo "MQTT password file already exists."
fi

echo ""
echo "Setup completed."
echo "Check MQTT_PASSWORD in .env before starting."
echo "It must match your simulator account password."
echo "Run ./scripts/start.sh to start WattWatch."