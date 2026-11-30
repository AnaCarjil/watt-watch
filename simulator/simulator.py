
import os
import json
import time
import uuid
import random
import math
import signal
import threading
from datetime import datetime, timezone

import paho.mqtt.client as mqtt


# Environment configuration
BROKER = os.getenv("MQTT_HOST", "localhost")
PORT = int(os.getenv("MQTT_PORT", "1883"))
HOME_ID = os.getenv("HOME_ID", str(uuid.uuid4()))
PUBLISH_INTERVAL = float(os.getenv("PUBLISH_INTERVAL", "2"))

MQTT_USERNAME = os.getenv("MQTT_USERNAME")
MQTT_PASSWORD = os.getenv("MQTT_PASSWORD")


# Validate configuration
def validate_configuration():
    uuid.UUID(HOME_ID)

    if not BROKER.strip():
        raise ValueError("MQTT_HOST cannot be empty")

    if not 1 <= PORT <= 65535:
        raise ValueError("Invalid MQTT port")

    if not math.isfinite(PUBLISH_INTERVAL) or PUBLISH_INTERVAL <= 0:
        raise ValueError("Publishing interval must be positive")

    if bool(MQTT_USERNAME) != bool(MQTT_PASSWORD):
        raise ValueError("Both MQTT credentials must be provided")


# Simulated household appliances
DEVICES = {
    "dev-fridge-01": {
        "name": "Fridge",
        "type": "fridge",
        "state": "on",
        "base_watts": 120.0,
    },
    "dev-kettle-02": {
        "name": "Kettle",
        "type": "kettle",
        "state": "off",
        "base_watts": 2000.0,
    },
    "dev-tv-03": {
        "name": "Living Room TV",
        "type": "tv",
        "state": "on",
        "base_watts": 95.0,
    },
    "dev-washer-04": {
        "name": "Washing Machine",
        "type": "washer",
        "state": "off",
        "base_watts": 500.0,
    },
    "dev-laptop-05": {
        "name": "Laptop Charger",
        "type": "charger",
        "state": "on",
        "base_watts": 65.0,
    },
}

stop_event = threading.Event()
connected_event = threading.Event()
device_lock = threading.Lock()


# Generate UTC timestamps
def now_iso():
    return datetime.now(timezone.utc).strftime(
        "%Y-%m-%dT%H:%M:%SZ"
    )


# Calculate simulated device consumption
def calculate_power(info, tick):
    if info["state"] == "off":
        watts = 0.0

    elif info["type"] == "fridge":
        if (tick // 5) % 2 == 0:
            watts = 120.0 + random.uniform(-3, 3)
        else:
            watts = 5.0

    else:
        watts = info["base_watts"] + random.uniform(-2.5, 2.5)

    return round(max(0.0, watts), 1)


# Validate MQTT commands
def validate_command(topic, raw_payload):
    parts = topic.split("/")

    if len(parts) != 4:
        raise ValueError("Invalid topic format")

    if parts[0] != "wattwatch":
        raise ValueError("Invalid topic prefix")

    if parts[1] != HOME_ID:
        raise ValueError("Invalid household ID")

    if parts[3] != "cmd":
        raise ValueError("Invalid message type")

    dev_id = parts[2]

    if dev_id not in DEVICES:
        raise ValueError("Unknown device ID")

    if len(raw_payload) > 1024:
        raise ValueError("Command payload is too large")

    payload = json.loads(raw_payload.decode("utf-8"))

    if not isinstance(payload, dict):
        raise ValueError("Payload must be a JSON object")

    cmd_id = payload.get("cmdId")
    action = payload.get("action")

    if not isinstance(cmd_id, str):
        raise ValueError("Invalid command ID")

    try:
        uuid.UUID(cmd_id)
    except ValueError:
        raise ValueError("Command ID must be a valid UUID")

    if action not in ("on", "off"):
        raise ValueError("Invalid command action")

    return dev_id, cmd_id, action


# MQTT connection callback
def on_connect(client, userdata, flags, reason_code, properties):
    if reason_code.is_failure:
        print(f"[ERROR] MQTT connection failed: {reason_code}")
        return

    print(f"\n[CONNECTED] Broker: {BROKER}:{PORT}")
    print(f"[HOME ID]   {HOME_ID}")
    print("-" * 60)

    with device_lock:
        for dev_id, info in DEVICES.items():
            print(
                f"  Device ID: {dev_id} | "
                f"{info['name']} ({info['state']})"
            )

            client.subscribe(
                f"wattwatch/{HOME_ID}/{dev_id}/cmd",
                qos=1,
            )

            client.publish(
                f"wattwatch/{HOME_ID}/{dev_id}/status",
                json.dumps({
                    "ts": now_iso(),
                    "state": info["state"],
                }),
                retain=True,
            )

    connected_event.set()
    print("-" * 60)


# MQTT disconnection callback
def on_disconnect(
    client, userdata, disconnect_flags, reason_code, properties
):
    connected_event.clear()
    print(f"[DISCONNECTED] {reason_code}")


# Process incoming MQTT commands
def on_message(client, userdata, msg):
    try:
        if msg.retain:
            raise ValueError("Retained commands are not allowed")

        dev_id, cmd_id, action = validate_command(
            msg.topic,
            msg.payload,
        )

        with device_lock:
            DEVICES[dev_id]["state"] = action

            ts = now_iso()

            # Publish the updated device status
            client.publish(
                f"wattwatch/{HOME_ID}/{dev_id}/status",
                json.dumps({
                    "ts": ts,
                    "state": action,
                }),
                retain=True,
            )

            # Immediately publish zero consumption when off
            if action == "off":
                client.publish(
                    f"wattwatch/{HOME_ID}/{dev_id}/power",
                    json.dumps({
                        "ts": ts,
                        "watts": 0.0,
                    }),
                )

            # Confirm successful command execution
            client.publish(
                f"wattwatch/{HOME_ID}/{dev_id}/ack",
                json.dumps({
                    "cmdId": cmd_id,
                    "state": action,
                    "ts": ts,
                }),
            )

        print(
            f"[CMD ACK] {dev_id} -> "
            f"{action.upper()} (cmdId={cmd_id})"
        )

    except (ValueError, TypeError) as error:
        print(f"[REJECTED COMMAND] {error}")


# Handle Docker shutdown signals
def handle_shutdown(signum, frame):
    stop_event.set()


# Main simulator function
def main():
    validate_configuration()

    signal.signal(signal.SIGTERM, handle_shutdown)
    signal.signal(signal.SIGINT, handle_shutdown)

    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"wattwatch-simulator-{uuid.uuid4().hex[:12]}",
    )

    client.on_connect = on_connect
    client.on_disconnect = on_disconnect
    client.on_message = on_message

    client.reconnect_delay_set(
        min_delay=1,
        max_delay=30,
    )

    # Optional MQTT authentication
    if MQTT_USERNAME and MQTT_PASSWORD:
        client.username_pw_set(
            MQTT_USERNAME,
            MQTT_PASSWORD,
        )

    print("[STARTING] WattWatch simulator")
    print(f"[CONFIG] Broker: {BROKER}:{PORT}")
    print(f"[CONFIG] Home ID: {HOME_ID}")
    print(f"[CONFIG] Interval: {PUBLISH_INTERVAL}s")

    client.connect_async(BROKER, PORT, 60)
    client.loop_start()

    try:
        tick = 0

        while not stop_event.is_set():
            if not connected_event.wait(timeout=1):
                continue

            if stop_event.is_set():
                break

            tick += 1

            with device_lock:
                for dev_id, info in DEVICES.items():
                    watts = calculate_power(info, tick)

                    client.publish(
                        f"wattwatch/{HOME_ID}/{dev_id}/power",
                        json.dumps({
                            "ts": now_iso(),
                            "watts": watts,
                        }),
                    )

            print(
                f"[{now_iso()}] Published readings "
                f"for {len(DEVICES)} devices."
            )

            stop_event.wait(PUBLISH_INTERVAL)

    finally:
        print("[STOPPING] WattWatch simulator")

        if connected_event.is_set():
            for dev_id in DEVICES:
                message = client.publish(
                    f"wattwatch/{HOME_ID}/{dev_id}/status",
                    json.dumps({
                        "ts": now_iso(),
                        "state": "offline",
                    }),
                    qos=1,
                    retain=True,
                )

                try:
                    message.wait_for_publish(timeout=2)
                except RuntimeError:
                    pass

        client.disconnect()
        client.loop_stop()

        print("[STOPPED] Simulator disconnected")


if __name__ == "__main__":
    main()
