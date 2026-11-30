
import json
import math
import unittest
from unittest.mock import patch, MagicMock

from simulator import (
    DEVICES,
    HOME_ID,
    calculate_power,
    validate_command,
    on_message,
)


VALID_COMMAND_ID = "12345678-1234-4234-8234-123456789012"

VALID_TOPIC = (
    f"wattwatch/{HOME_ID}/dev-kettle-02/cmd"
)


class TestPowerCalculation(unittest.TestCase):

    def test_five_devices_exist(self):
        self.assertEqual(len(DEVICES), 5)

    def test_off_device_consumes_zero(self):
        device = DEVICES["dev-kettle-02"].copy()
        device["state"] = "off"

        self.assertEqual(
            calculate_power(device, 1),
            0.0,
        )

    def test_kettle_power_when_on(self):
        device = DEVICES["dev-kettle-02"].copy()
        device["state"] = "on"

        watts = calculate_power(device, 1)

        self.assertGreaterEqual(watts, 1997.5)
        self.assertLessEqual(watts, 2002.5)

    def test_fridge_idle_power(self):
        device = DEVICES["dev-fridge-01"].copy()
        device["state"] = "on"

        self.assertEqual(
            calculate_power(device, 5),
            5.0,
        )

    def test_fridge_active_power(self):
        device = DEVICES["dev-fridge-01"].copy()
        device["state"] = "on"

        watts = calculate_power(device, 10)

        self.assertGreaterEqual(watts, 117.0)
        self.assertLessEqual(watts, 123.0)

    def test_all_power_readings_are_valid(self):
        for device in DEVICES.values():
            for tick in range(20):
                watts = calculate_power(device, tick)

                self.assertTrue(math.isfinite(watts))
                self.assertGreaterEqual(watts, 0)


class TestCommandValidation(unittest.TestCase):

    def create_payload(self, action="on"):
        return json.dumps({
            "cmdId": VALID_COMMAND_ID,
            "action": action,
        }).encode("utf-8")

    def test_valid_on_command(self):
        result = validate_command(
            VALID_TOPIC,
            self.create_payload("on"),
        )

        self.assertEqual(
            result,
            (
                "dev-kettle-02",
                VALID_COMMAND_ID,
                "on",
            ),
        )

    def test_valid_off_command(self):
        result = validate_command(
            VALID_TOPIC,
            self.create_payload("off"),
        )

        self.assertEqual(result[2], "off")

    def test_invalid_action(self):
        with self.assertRaises(ValueError):
            validate_command(
                VALID_TOPIC,
                self.create_payload("invalid"),
            )

    def test_malformed_json(self):
        with self.assertRaises(ValueError):
            validate_command(
                VALID_TOPIC,
                b"invalid-json",
            )

    def test_unknown_device(self):
        topic = (
            f"wattwatch/{HOME_ID}/unknown-device/cmd"
        )

        with self.assertRaises(ValueError):
            validate_command(
                topic,
                self.create_payload(),
            )

    def test_invalid_household(self):
        topic = "wattwatch/other-home/dev-kettle-02/cmd"

        with self.assertRaises(ValueError):
            validate_command(
                topic,
                self.create_payload(),
            )

    def test_invalid_topic_prefix(self):
        topic = (
            f"unknown/{HOME_ID}/dev-kettle-02/cmd"
        )

        with self.assertRaises(ValueError):
            validate_command(
                topic,
                self.create_payload(),
            )

    def test_invalid_command_id(self):
        payload = json.dumps({
            "cmdId": "invalid-id",
            "action": "on",
        }).encode("utf-8")

        with self.assertRaises(ValueError):
            validate_command(VALID_TOPIC, payload)

    def test_missing_command_id(self):
        payload = json.dumps({
            "action": "on",
        }).encode("utf-8")

        with self.assertRaises(ValueError):
            validate_command(VALID_TOPIC, payload)

    def test_oversized_payload(self):
        with self.assertRaises(ValueError):
            validate_command(
                VALID_TOPIC,
                b"x" * 2048,
            )

    def test_json_array_is_rejected(self):
        with self.assertRaises(ValueError):
            validate_command(
                VALID_TOPIC,
                b'["on", "off"]',
            )


class TestRemoteControl(unittest.TestCase):

    def setUp(self):
        self.client = MagicMock()

        self.original_state = (
            DEVICES["dev-kettle-02"]["state"]
        )

    def tearDown(self):
        DEVICES["dev-kettle-02"]["state"] = (
            self.original_state
        )

    def create_message(self, action):
        message = MagicMock()

        message.topic = VALID_TOPIC
        message.retain = False

        message.payload = json.dumps({
            "cmdId": VALID_COMMAND_ID,
            "action": action,
        }).encode("utf-8")

        return message

    def test_switch_device_on(self):
        DEVICES["dev-kettle-02"]["state"] = "off"

        on_message(
            self.client,
            None,
            self.create_message("on"),
        )

        self.assertEqual(
            DEVICES["dev-kettle-02"]["state"],
            "on",
        )

    def test_switch_device_off(self):
        DEVICES["dev-kettle-02"]["state"] = "on"

        on_message(
            self.client,
            None,
            self.create_message("off"),
        )

        self.assertEqual(
            DEVICES["dev-kettle-02"]["state"],
            "off",
        )

    def test_invalid_command_preserves_state(self):
        DEVICES["dev-kettle-02"]["state"] = "off"

        on_message(
            self.client,
            None,
            self.create_message("invalid"),
        )

        self.assertEqual(
            DEVICES["dev-kettle-02"]["state"],
            "off",
        )

        self.client.publish.assert_not_called()

    def test_command_acknowledgment(self):
        on_message(
            self.client,
            None,
            self.create_message("on"),
        )

        ack_messages = [
            call
            for call in self.client.publish.call_args_list
            if call.args[0].endswith("/ack")
        ]

        self.assertEqual(len(ack_messages), 1)

        acknowledgment = json.loads(
            ack_messages[0].args[1]
        )

        self.assertEqual(
            acknowledgment["cmdId"],
            VALID_COMMAND_ID,
        )

        self.assertEqual(
            acknowledgment["state"],
            "on",
        )

    def test_retained_command_is_rejected(self):
        DEVICES["dev-kettle-02"]["state"] = "off"

        message = self.create_message("on")
        message.retain = True

        on_message(
            self.client,
            None,
            message,
        )

        self.assertEqual(
            DEVICES["dev-kettle-02"]["state"],
            "off",
        )

        self.client.publish.assert_not_called()


if __name__ == "__main__":
    unittest.main()
