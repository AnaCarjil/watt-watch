#!/usr/bin/env bash

set -e

cd "$(dirname "$0")/.."

echo "Running Python unit tests..."

docker compose build simulator

docker compose run --rm --no-deps simulator \
    python -m unittest discover -s tests -v

echo ""
echo "Running Flutter tests..."

cd mobile_app

flutter pub get
flutter test --platform chrome --reporter expanded

echo ""
echo "All test suites passed successfully."