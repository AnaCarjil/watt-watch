#!/usr/bin/env bash

set -e

cd "$(dirname "$0")/.."

echo "Stopping WattWatch..."

docker compose down

echo "WattWatch stopped successfully."