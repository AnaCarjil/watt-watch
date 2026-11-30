import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:uuid/uuid.dart';

void main() {
  runApp(const MyApp());
}

// Application configuration
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WattWatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F7F5),
      ),
      home: const DashboardPage(),
    );
  }
}

// Household device model
class Device {
  final String id;
  final String name;
  final IconData icon;

  double? watts;
  String status;

  Device({
    required this.id,
    required this.name,
    required this.icon,
    this.watts,
    this.status = 'Waiting for data',
  });
}

// Input validation functions
class InputValidator {
  static bool isValidUuid(dynamic value) {
    if (value is! String) return false;

    return RegExp(
      r'^[0-9a-fA-F]{8}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{12}$',
    ).hasMatch(value);
  }

  static bool isValidPower(dynamic value) {
    return value is num && value.isFinite && value >= 0;
  }

  static bool isValidState(dynamic value) {
    return value == 'on' || value == 'off' || value == 'offline';
  }

  static bool isValidTimestamp(dynamic value) {
    if (value is! String) return false;

    return DateTime.tryParse(value) != null;
  }

  static bool isValidUsername(String username) {
    return RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(username);
  }

  static bool isValidPassword(String password) {
    return password.isNotEmpty && password.length <= 256;
  }

  static double calculateTotalPower(List<Device> devices) {
    return devices.fold(0.0, (total, device) {
      if (device.status == 'on' && isValidPower(device.watts)) {
        return total + device.watts!;
      }

      return total;
    });
  }

  static int countActiveDevices(List<Device> devices) {
    return devices.where((device) => device.status == 'on').length;
  }
}

// Main application page
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final String homeId = const String.fromEnvironment('HOME_ID');

  final usernameController = TextEditingController(text: 'dashboard');

  final passwordController = TextEditingController();

  final formKey = GlobalKey<FormState>();

  MqttBrowserClient? client;
  StreamSubscription? mqttSubscription;

  bool isConnected = false;
  bool isConnecting = false;
  bool showPassword = false;

  String connectionMessage = 'Not connected';
  String? loginError;

  final Map<String, String> pendingCommands = {};
  final Map<String, String> pendingActions = {};
  final Map<String, Timer> commandTimers = {};

  final List<Device> devices = [
    Device(id: 'dev-fridge-01', name: 'Fridge', icon: Icons.kitchen),
    Device(id: 'dev-kettle-02', name: 'Kettle', icon: Icons.coffee),
    Device(id: 'dev-tv-03', name: 'Living Room TV', icon: Icons.tv),
    Device(
      id: 'dev-washer-04',
      name: 'Washing Machine',
      icon: Icons.local_laundry_service,
    ),
    Device(id: 'dev-laptop-05', name: 'Laptop Charger', icon: Icons.laptop_mac),
  ];

  // Authenticate and connect to MQTT
  Future<void> connectMQTT() async {
    if (isConnecting || isConnected) return;

    if (!(formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (!InputValidator.isValidUuid(homeId)) {
      setState(() {
        loginError = 'Invalid or missing Home ID.';
      });
      return;
    }

    final username = usernameController.text.trim();
    final password = passwordController.text;

    setState(() {
      isConnecting = true;
      loginError = null;
      connectionMessage = 'Connecting to MQTT...';
    });

    final clientId = 'wattwatch-${const Uuid().v4()}';

    final mqttClient = MqttBrowserClient('ws://localhost/mqtt', clientId);

    client = mqttClient;

    mqttClient.port = 9001;
    mqttClient.keepAlivePeriod = 20;
    mqttClient.logging(on: false);
    mqttClient.setProtocolV311();
    mqttClient.websocketProtocols = ['mqtt'];

    mqttClient.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean();

    mqttClient.onDisconnected = () {
      if (!mounted || client != mqttClient) return;

      if (isConnecting) return;

      clearPendingCommands();
      resetDevices();

      setState(() {
        isConnected = false;
        connectionMessage = 'Connection lost';
        loginError = 'Connection lost. Please connect again.';
      });
    };

    try {
      // Credentials are supplied at runtime
      await mqttClient.connect(username, password);

      if (!mounted || client != mqttClient) {
        mqttClient.disconnect();
        return;
      }

      if (mqttClient.connectionStatus?.state != MqttConnectionState.connected) {
        throw StateError('MQTT connection rejected');
      }

      mqttSubscription = mqttClient.updates!.listen((messages) {
        for (final message in messages) {
          if (message.payload is! MqttPublishMessage) {
            continue;
          }

          final received = message.payload as MqttPublishMessage;

          final payload = MqttPublishPayload.bytesToStringAsString(
            received.payload.message,
          );

          handleMessage(message.topic, payload);
        }
      });

      mqttClient.subscribe('wattwatch/$homeId/+/power', MqttQos.atMostOnce);

      mqttClient.subscribe('wattwatch/$homeId/+/status', MqttQos.atMostOnce);

      mqttClient.subscribe('wattwatch/$homeId/+/ack', MqttQos.atMostOnce);

      passwordController.clear();

      setState(() {
        isConnected = true;
        isConnecting = false;
        loginError = null;
        connectionMessage = 'Connected to MQTT';
      });

      debugPrint('MQTT authentication successful');
    } catch (_) {
      mqttClient.onDisconnected = null;
      mqttClient.disconnect();

      if (!mounted || client != mqttClient) return;

      client = null;

      mqttSubscription?.cancel();
      mqttSubscription = null;

      setState(() {
        isConnected = false;
        isConnecting = false;
        connectionMessage = 'Connection failed';
        loginError =
            'Connection failed. Check your credentials '
            'and whether the MQTT broker is running.';
      });
    }
  }

  // Process and validate incoming MQTT messages
  void handleMessage(String topic, String payload) {
    if (!mounted) return;

    final parts = topic.split('/');

    if (parts.length != 4 || parts[0] != 'wattwatch' || parts[1] != homeId) {
      debugPrint('Rejected invalid MQTT topic');
      return;
    }

    final deviceId = parts[2];
    final messageType = parts[3];

    final index = devices.indexWhere((device) => device.id == deviceId);

    if (index == -1) {
      debugPrint('Rejected unknown device');
      return;
    }

    if (payload.length > 4096) {
      debugPrint('Rejected oversized MQTT payload');
      return;
    }

    try {
      final decoded = jsonDecode(payload);

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected JSON object');
      }

      final data = decoded;
      final device = devices[index];

      if (!InputValidator.isValidTimestamp(data['ts'])) {
        throw const FormatException('Invalid timestamp');
      }

      // Validate power readings
      if (messageType == 'power') {
        if (!InputValidator.isValidPower(data['watts'])) {
          throw const FormatException('Invalid power reading');
        }

        setState(() {
          device.watts = (data['watts'] as num).toDouble();
        });
      }
      // Validate device status
      else if (messageType == 'status') {
        if (!InputValidator.isValidState(data['state'])) {
          throw const FormatException('Invalid device state');
        }

        setState(() {
          if (!pendingCommands.containsKey(deviceId) ||
              data['state'] == 'offline') {
            device.status = data['state'] as String;

            if (device.status == 'off') {
              device.watts = 0.0;
            }

            if (device.status == 'offline') {
              device.watts = null;
              commandTimers.remove(deviceId)?.cancel();
              pendingCommands.remove(deviceId);
              pendingActions.remove(deviceId);
            }
          }
        });
      }
      // Validate command acknowledgments
      else if (messageType == 'ack') {
        final commandId = data['cmdId'];
        final state = data['state'];

        if (!InputValidator.isValidUuid(commandId)) {
          throw const FormatException('Invalid command acknowledgment ID');
        }

        if (state != 'on' && state != 'off') {
          throw const FormatException('Invalid acknowledgment state');
        }

        if (!pendingCommands.containsKey(deviceId) ||
            pendingCommands[deviceId] != commandId ||
            pendingActions[deviceId] != state) {
          debugPrint('Ignored unmatched acknowledgment');
          return;
        }

        commandTimers.remove(deviceId)?.cancel();

        setState(() {
          pendingCommands.remove(deviceId);
          pendingActions.remove(deviceId);

          device.status = state as String;

          if (device.status == 'off') {
            device.watts = 0.0;
          }
        });

        debugPrint(
          'Command confirmed: '
          '${device.name} ${device.status}',
        );
      } else {
        debugPrint('Rejected unknown message type');
      }
    } catch (_) {
      debugPrint('Rejected invalid MQTT payload');
    }
  }

  // Send an authenticated remote command
  void sendCommand(Device device, bool turnOn) {
    final mqttClient = client;

    if (!isConnected ||
        mqttClient == null ||
        device.status == 'offline' ||
        pendingCommands.containsKey(device.id)) {
      return;
    }

    final commandId = const Uuid().v4();
    final action = turnOn ? 'on' : 'off';

    final payload = jsonEncode({'cmdId': commandId, 'action': action});

    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);

    setState(() {
      pendingCommands[device.id] = commandId;
      pendingActions[device.id] = action;
    });

    commandTimers[device.id] = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;

      setState(() {
        pendingCommands.remove(device.id);
        pendingActions.remove(device.id);
        commandTimers.remove(device.id);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No response from ${device.name}')),
      );
    });

    try {
      mqttClient.publishMessage(
        'wattwatch/$homeId/${device.id}/cmd',
        MqttQos.atLeastOnce,
        builder.payload!,
      );

      debugPrint('Command sent: ${device.name} $action');
    } catch (_) {
      commandTimers.remove(device.id)?.cancel();

      setState(() {
        pendingCommands.remove(device.id);
        pendingActions.remove(device.id);
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to send command')));
    }
  }

  // Remove outstanding commands
  void clearPendingCommands() {
    for (final timer in commandTimers.values) {
      timer.cancel();
    }

    commandTimers.clear();
    pendingCommands.clear();
    pendingActions.clear();
  }

  // Reset dashboard data
  void resetDevices() {
    for (final device in devices) {
      device.watts = null;
      device.status = 'Waiting for data';
    }
  }

  // Disconnect from MQTT
  void disconnectMQTT() {
    clearPendingCommands();

    mqttSubscription?.cancel();
    mqttSubscription = null;

    final mqttClient = client;
    client = null;

    mqttClient?.onDisconnected = null;
    mqttClient?.disconnect();

    passwordController.clear();
    resetDevices();

    setState(() {
      isConnected = false;
      isConnecting = false;
      connectionMessage = 'Not connected';
      loginError = null;
    });
  }

  // Dashboard calculations
  double get totalPower {
    return InputValidator.calculateTotalPower(devices);
  }

  int get activeDevices {
    return InputValidator.countActiveDevices(devices);
  }

  bool get hasReadings {
    return devices.any((device) => device.watts != null);
  }

  @override
  void dispose() {
    clearPendingCommands();

    mqttSubscription?.cancel();

    client?.onDisconnected = null;
    client?.disconnect();

    usernameController.dispose();
    passwordController.dispose();

    super.dispose();
  }

  // Select login screen or dashboard
  @override
  Widget build(BuildContext context) {
    if (!isConnected) {
      return buildLoginScreen();
    }

    return buildDashboard();
  }

  // MQTT authentication screen
  Widget buildLoginScreen() {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        title: const Text('WattWatch'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              color: Colors.white,
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.bolt, size: 70, color: Colors.green.shade800),

                      const SizedBox(height: 12),

                      Text(
                        'WattWatch',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade800,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Household Energy Tracker',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),

                      const SizedBox(height: 30),

                      const Text(
                        'Connect to WattWatch',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 20),

                      TextFormField(
                        controller: usernameController,
                        enabled: !isConnecting,
                        decoration: const InputDecoration(
                          labelText: 'MQTT Username',
                          prefixIcon: Icon(Icons.person),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (!InputValidator.isValidUsername(
                            value?.trim() ?? '',
                          )) {
                            return 'Enter a valid username';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: passwordController,
                        obscureText: !showPassword,
                        enabled: !isConnecting,
                        decoration: InputDecoration(
                          labelText: 'MQTT Password',
                          prefixIcon: const Icon(Icons.lock),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                showPassword = !showPassword;
                              });
                            },
                          ),
                        ),
                        validator: (value) {
                          if (!InputValidator.isValidPassword(value ?? '')) {
                            return 'Enter a valid password';
                          }

                          return null;
                        },
                        onFieldSubmitted: (_) {
                          if (!isConnecting) {
                            connectMQTT();
                          }
                        },
                      ),

                      if (loginError != null) ...[
                        const SizedBox(height: 16),

                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            loginError!,
                            style: TextStyle(color: Colors.red.shade800),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      FilledButton(
                        onPressed: isConnecting ? null : connectMQTT,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green.shade800,
                          padding: const EdgeInsets.all(16),
                        ),
                        child: isConnecting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Connect',
                                style: TextStyle(fontSize: 16),
                              ),
                      ),

                      const SizedBox(height: 20),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user,
                            color: Colors.green.shade800,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Flexible(
                            child: Text(
                              'MQTT authenticated access',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Main dashboard
  Widget buildDashboard() {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green.shade800,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.bolt, size: 30),
            SizedBox(width: 8),
            Text('WattWatch', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Disconnect',
            onPressed: disconnectMQTT,
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 750),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Household Energy Tracker',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              const Text(
                'Monitor and manage your energy consumption.',
                style: TextStyle(color: Colors.grey),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  const Icon(Icons.circle, size: 12, color: Colors.green),
                  const SizedBox(width: 8),
                  Text(connectionMessage),
                ],
              ),

              const SizedBox(height: 8),

              const Row(
                children: [
                  Icon(Icons.verified_user, color: Colors.green, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Authenticated MQTT session',
                    style: TextStyle(color: Colors.green, fontSize: 13),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Total household consumption
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.green.shade800,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total household power',
                      style: TextStyle(color: Colors.white70, fontSize: 16),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      hasReadings
                          ? '${totalPower.toStringAsFixed(1)} W'
                          : '-- W',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      hasReadings
                          ? '$activeDevices of '
                                '${devices.length} devices active'
                          : 'Waiting for device readings',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'My Devices',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              ...devices.map((device) => buildDeviceCard(device)),
            ],
          ),
        ),
      ),
    );
  }

  // Individual appliance card
  Widget buildDeviceCard(Device device) {
    final isOn = device.status == 'on';

    final isOffline = device.status == 'offline';

    final isPending = pendingCommands.containsKey(device.id);

    final canControl =
        isConnected &&
        !isOffline &&
        !isPending &&
        (device.status == 'on' || device.status == 'off');

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                device.icon,
                color: isOffline ? Colors.grey : Colors.green.shade800,
                size: 28,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    device.watts == null || isOffline
                        ? '-- W'
                        : '${device.watts!.toStringAsFixed(1)} W',
                    style: const TextStyle(fontSize: 16, color: Colors.black87),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    isPending
                        ? 'Waiting for confirmation...'
                        : isOffline
                        ? 'Offline'
                        : device.status == 'on'
                        ? 'On'
                        : device.status == 'off'
                        ? 'Off'
                        : device.status,
                    style: TextStyle(
                      color: isPending
                          ? Colors.orange
                          : isOffline
                          ? Colors.red
                          : isOn
                          ? Colors.green
                          : Colors.grey,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            if (isPending)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),

            const SizedBox(width: 10),

            Switch(
              value: isOn,
              onChanged: canControl
                  ? (value) => sendCommand(device, value)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
