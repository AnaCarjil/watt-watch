
# WattWatch – Household Energy Usage Tracker

## 1. Project Overview

WattWatch is an IoT-based household energy monitoring and device control system developed as part of the Interdisciplinary Project course.

The application allows users to monitor the instantaneous power consumption of simulated household appliances, visualize total household power and remotely switch devices on or off.

The second implementation increment introduces a fully containerized deployment, MQTT authentication, topic-based access control, input validation and automated testing.

## 2. Implemented Features

### First Implementation Deliverable

- Real-time household power monitoring.
- Individual appliance power readings.
- Device on/off status.
- Total household power calculation.
- Active device counter.
- Remote appliance control.
- MQTT command acknowledgments.
- Command timeout handling.
- Configurable household identifier.

### Second Implementation Deliverable

- Fully containerized system using Docker.
- Docker Compose orchestration.
- Local Eclipse Mosquitto MQTT broker.
- Flutter Web deployment using Nginx.
- MQTT username and password authentication.
- Role-based MQTT topic access control.
- Environment-based configuration.
- Password hashing.
- Python and Flutter input validation.
- Automated unit and widget testing.
- Installation, startup, shutdown and testing scripts.

## 3. System Architecture

```mermaid
flowchart TD
    U["User / Google Chrome"]

    subgraph Docker["Docker Compose Environment"]
        W["Flutter Web + Nginx"]
        M["Eclipse Mosquitto MQTT Broker"]
        S["Python Device Simulator"]
        V[("MQTT Persistence Volume")]

        S <-->|"MQTT TCP - 1883"| M
        M --- V
    end

    U -->|"HTTP - localhost:8080"| W
    U <-->|"MQTT WebSockets - localhost:9001"| M

    E["Local .env Configuration"] --> S
    E -->|"Home ID at build time"| W
    A["Password File and ACL"] --> M
```

The Flutter application is compiled into static web files and served by Nginx.

The browser communicates directly with the Mosquitto broker through MQTT over WebSockets.

The Python simulator communicates with Mosquitto using standard MQTT over TCP on the internal Docker network.

## 4. Services

| Service | Container | Technology | Responsibility |
|---|---|---|---|
| mqtt | wattwatch-mqtt | Eclipse Mosquitto | MQTT message routing, authentication and authorization |
| simulator | wattwatch-simulator | Python 3.12, Paho MQTT | Appliance simulation, power readings and command execution |
| web | wattwatch-web | Flutter 3.41.8, Nginx | User interface and household monitoring |

### Network Ports

| Port | Protocol | Purpose |
|---|---|---|
| 8080 | HTTP | WattWatch web application |
| 1883 | MQTT TCP | MQTT communication and local testing |
| 9001 | MQTT WebSockets | Browser MQTT communication |

Published ports are restricted to localhost.

## 5. Technology Stack

- Flutter and Dart
- Python 3.12
- Paho MQTT
- Eclipse Mosquitto
- Nginx
- Docker
- Docker Compose
- Python unittest
- Flutter test
- Git and GitHub

## 6. Simulated Appliances

| Device ID | Appliance | Nominal Power | Initial State |
|---|---|---|---|
| dev-fridge-01 | Fridge | 120 W | On |
| dev-kettle-02 | Kettle | 2000 W | Off |
| dev-tv-03 | Living Room TV | 95 W | On |
| dev-washer-04 | Washing Machine | 500 W | Off |
| dev-laptop-05 | Laptop Charger | 65 W | On |

The simulator publishes readings every two seconds by default.

Power values include simulated fluctuations. The fridge alternates between active and idle consumption.

## 7. MQTT Communication Interfaces

WattWatch uses MQTT rather than REST APIs for device communication.

The general topic structure is:

    wattwatch/{homeId}/{deviceId}/{messageType}

### Power Readings

Topic:

    wattwatch/{homeId}/{deviceId}/power

Example payload:

```json
{
  "ts": "2026-11-30T18:00:00Z",
  "watts": 120.5
}
```

Published by the simulator and consumed by the dashboard.

### Device Status

Topic:

    wattwatch/{homeId}/{deviceId}/status

Example payload:

```json
{
  "ts": "2026-11-30T18:00:00Z",
  "state": "on"
}
```

Supported states are on, off and offline.

Status messages are retained by the broker.

### Remote Commands

Topic:

    wattwatch/{homeId}/{deviceId}/cmd

Example payload:

```json
{
  "cmdId": "12345678-1234-4234-8234-123456789012",
  "action": "on"
}
```

The dashboard publishes commands using MQTT QoS 1.

Supported actions are on and off.

### Command Acknowledgments

Topic:

    wattwatch/{homeId}/{deviceId}/ack

Example payload:

```json
{
  "cmdId": "12345678-1234-4234-8234-123456789012",
  "state": "on",
  "ts": "2026-11-30T18:00:00Z"
}
```

The dashboard matches the acknowledgment to the pending command identifier and requested state.

A five-second timeout is used when waiting for confirmation.

## 8. Installation and Execution

### Prerequisites

- Git
- Docker Desktop or Docker Engine with Docker Compose
- Bash
- A web browser
- Internet access for the initial Docker build

A local Python or Flutter installation is not required for normal Docker deployment.

Flutter and Google Chrome are required locally when running the frontend test suite.

### Clone the Repository

```bash
git clone https://github.com/AnaCarjil/watt-watch.git
cd watt-watch
```

Use the feature/docker-deployment branch until the second implementation deliverable is merged into main.

### Initial Configuration

Make the scripts executable:

```bash
chmod +x scripts/*.sh
```

Run the setup script:

```bash
./scripts/setup.sh
```

The setup script creates the local environment configuration and MQTT password file if they do not already exist.

Choose separate passwords for the simulator and dashboard accounts.

Open the generated .env file and set MQTT_PASSWORD to the simulator account password chosen during setup.

Do not commit this file.

The dashboard password is entered through the web login interface.

### Environment Variables

| Variable | Description |
|---|---|
| HOME_ID | Household UUID |
| MQTT_HOST | Internal MQTT broker hostname |
| MQTT_PORT | MQTT TCP port |
| PUBLISH_INTERVAL | Reading interval in seconds |
| MQTT_USERNAME | Simulator MQTT username |
| MQTT_PASSWORD | Simulator MQTT password |

The default demonstration household identifier must match the identifier configured in mosquitto/acl.

Changing the Home ID also requires updating the ACL and rebuilding the web application.

### Start WattWatch

```bash
./scripts/start.sh
```

Alternatively:

```bash
docker compose up -d --build
```

Open the application:

http://localhost:8080

Enter the dashboard username and the dashboard password created during setup.

### Check Running Services

```bash
docker compose ps
```

### View Logs

```bash
docker compose logs -f simulator
```

```bash
docker compose logs mqtt
```

### Stop WattWatch

```bash
./scripts/stop.sh
```

Alternatively:

```bash
docker compose down
```

## 9. Security and Input Validation

### Authentication

Anonymous MQTT connections are disabled.

The broker requires a valid username and password.

Separate accounts are used for the simulator and dashboard.

### Topic Access Control

| Operation | Simulator | Dashboard |
|---|---|---|
| Publish power readings | Allowed | Denied |
| Publish device status | Allowed | Denied |
| Publish acknowledgments | Allowed | Denied |
| Publish commands | Denied | Allowed |
| Read commands | Allowed | Denied |
| Read power and status | Denied | Allowed |
| Read acknowledgments | Denied | Allowed |

Permissions are restricted to the configured demonstration household.

### Secrets Management

- Environment variables are used for simulator credentials.
- Mosquitto stores hashed passwords.
- Dashboard credentials are entered at runtime.
- Passwords are not hardcoded into Flutter.
- The .env and mosquitto/passwd files are excluded from Git.
- The .env.example file provides configuration placeholders.

### Python Validation

The simulator validates:

- Household identifiers.
- Device identifiers.
- MQTT topic structure.
- Command UUIDs.
- Allowed command actions.
- JSON payload structure.
- Maximum payload size.
- Retained command restrictions.
- Environment configuration.

Invalid commands are rejected without changing device state.

### Flutter Validation

The frontend validates:

- Household and command UUIDs.
- Numeric, finite and non-negative power readings.
- Supported device states.
- Timestamp parseability.
- Username and password input.
- MQTT topic structure.
- JSON payload structure.
- Command acknowledgment identifiers and states.

## 10. Automated Testing

### Run All Tests

```bash
./scripts/test.sh
```

### Python Tests

```bash
docker compose build simulator

docker compose run --rm --no-deps simulator \
    python -m unittest discover -s tests -v
```

### Flutter Tests

```bash
cd mobile_app

flutter pub get

flutter test --platform chrome --reporter expanded
```

### Verified Test Results

| Test Category | Passed |
|---|---:|
| Python power calculations | 6/6 |
| Python command validation | 11/11 |
| Python remote control and acknowledgments | 5/5 |
| Flutter UUID validation | 4/4 |
| Flutter power validation | 7/7 |
| Flutter device state validation | 4/4 |
| Flutter timestamp validation | 2/2 |
| Flutter credential validation | 6/6 |
| Flutter dashboard calculations | 4/4 |
| Flutter authentication interface | 2/2 |
| Total | 51/51 |

All 51 automated tests passed on November 30, 2026.

### Manual Security and Integration Tests

| Test | Result |
|---|---|
| Docker deployment with three services | Passed |
| Live MQTT power readings | Passed |
| Remote device control in Docker | Passed |
| Valid MQTT credentials | Accepted |
| Anonymous MQTT connection | Rejected |
| Incorrect MQTT password | Rejected |
| Invalid command action | Rejected |
| Malformed JSON | Rejected |
| Unauthorized dashboard power publication | Rejected |
| Sensitive files excluded from Git | Verified |

## 11. Project Structure

    watt-watch/
    ├── mobile_app/
    │   ├── lib/
    │   │   └── main.dart
    │   ├── test/
    │   │   └── widget_test.dart
    │   ├── Dockerfile
    │   ├── .dockerignore
    │   ├── nginx.conf
    │   └── pubspec.yaml
    ├── simulator/
    │   ├── simulator.py
    │   ├── requirements.txt
    │   ├── Dockerfile
    │   ├── .dockerignore
    │   └── tests/
    │       └── test_simulator.py
    ├── mosquitto/
    │   ├── mosquitto.conf
    │   └── acl
    ├── scripts/
    │   ├── setup.sh
    │   ├── start.sh
    │   ├── stop.sh
    │   └── test.sh
    ├── .env.example
    ├── .gitignore
    ├── docker-compose.yml
    ├── SPRINT_1_BACKLOG.md
    ├── SPRINT_2_BACKLOG.md
    ├── WEB_QUICKSTART.md
    └── README.md

Local .env and mosquitto/passwd files are generated during setup and are not included in the repository.

## 12. Development Workflow

The project uses Git feature branches and pull requests.

The second implementation increment is developed on:

    feature/docker-deployment

The previous implementation is preserved in the repository history.

## 13. Current Limitations and Future Work

The current system is a local development and demonstration environment.

Remaining improvements include:

- TLS encryption for MQTT and HTTP communication.
- Full Firebase user authentication.
- Persistent household and device management.
- Historical energy consumption.
- Electricity cost estimation.
- Notifications and alerts.
- Automatic frontend reconnection.
- Unexpected device failure detection.
- Improved command timeout state synchronization.
- Multi-household authorization.
- Additional automated integration tests.

The current MQTT authentication mechanism does not replace full application-level user authentication.

Passing all implemented tests does not imply complete code coverage or production-level security.
