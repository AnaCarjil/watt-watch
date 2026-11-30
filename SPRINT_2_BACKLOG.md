
# WattWatch — Sprint 2 Backlog

## Sprint Goal

Deliver a fully containerized, authenticated and validated WattWatch implementation with reproducible deployment, automated testing and comprehensive technical documentation.

## Technical Tasks

| ID | Task | Priority | Status |
|---|---|---|---|
| TECH-201 | Install and configure Docker | High | Done |
| TECH-202 | Configure local Mosquitto broker | High | Done |
| TECH-203 | Containerize Python simulator | High | Done |
| TECH-204 | Containerize Flutter Web and Nginx | High | Done |
| TECH-205 | Implement Docker Compose orchestration | High | Done |
| TECH-206 | Configure environment variables | High | Done |
| TECH-207 | Implement MQTT authentication | High | Done |
| TECH-208 | Configure MQTT access control | High | Done |
| TECH-209 | Implement Python command validation | High | Done |
| TECH-210 | Implement Flutter input validation | High | Done |
| TECH-211 | Implement MQTT login interface | High | Done |
| TECH-212 | Verify unauthorized connection rejection | High | Done |
| TECH-213 | Verify invalid command rejection | High | Done |
| TECH-214 | Verify unauthorized publication rejection | High | Done |
| TECH-215 | Implement Python automated tests | High | Done |
| TECH-216 | Implement Flutter automated tests | High | Done |
| TECH-217 | Implement installation and execution scripts | High | Implemented |
| TECH-218 | Document system architecture | High | Prepared |
| TECH-219 | Document MQTT service interfaces | High | Prepared |
| TECH-220 | Verify clean installation | High | Pending |
| TECH-221 | Publish second deliverable on GitHub | High | Pending |

## User Stories

| ID | User Story | Status |
|---|---|---|
| US-201 | As a developer, I want to launch all services with Docker Compose so that deployment is simplified. | Demonstrated |
| US-202 | As a user, I want to authenticate before accessing the dashboard. | Demonstrated |
| US-203 | As a user, I want to receive valid power readings. | Validation implemented and tested |
| US-204 | As a system administrator, I want unauthorized MQTT operations to be restricted. | Core restriction demonstrated |
| US-205 | As a developer, I want automated tests to verify critical system functionality. | Demonstrated |
| US-206 | As a developer, I want installation and execution instructions so that I can reproduce the deployment. | Prepared |

## Automated Test Results

- Python tests: 22/22 passed.
- Flutter tests: 29/29 passed.
- Total: 51/51 passed.
- Failed tests: 0.

## Security Testing

- Anonymous connections rejected.
- Incorrect passwords rejected.
- Valid credentials accepted.
- Invalid commands rejected.
- Malformed JSON rejected.
- Unauthorized dashboard power publication rejected.
- Sensitive local files excluded from Git.

## Known Technical Issues

- MQTT and HTTP traffic are not encrypted with TLS.
- Full Firebase authentication is not implemented.
- Device management is not persistent.
- Automatic frontend reconnection remains pending.
- Unexpected device failure detection remains pending.
- Clean installation and shutdown script verification remain pending.
- Multi-household access control requires further development.

## Sprint Review

The second increment demonstrates a working three-service Docker deployment, authenticated MQTT communication, live power monitoring, remote control and automated testing.

Professor feedback will be recorded during the sprint review.

## Sprint Retrospective

Suggested discussion points:

- Successful migration from the public MQTT broker to a local containerized broker.
- Improved deployment consistency through Docker Compose.
- Security improvements through authentication and topic access control.
- Improved reliability through input validation and automated testing.
- Need for earlier integration testing and reproducible configuration.

Actual team contributions, feedback and improvement actions should be confirmed by the team during the retrospective.
