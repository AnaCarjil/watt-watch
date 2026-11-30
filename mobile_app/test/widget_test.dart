import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/main.dart';

void main() {
  // UUID validation
  group('UUID validation', () {
    test('Accept valid UUID', () {
      expect(
        InputValidator.isValidUuid('11111111-2222-4333-8444-555555555555'),
        isTrue,
      );
    });

    test('Reject invalid UUID', () {
      expect(InputValidator.isValidUuid('invalid-id'), isFalse);
    });

    test('Reject empty UUID', () {
      expect(InputValidator.isValidUuid(''), isFalse);
    });

    test('Reject null UUID', () {
      expect(InputValidator.isValidUuid(null), isFalse);
    });
  });

  // Power reading validation
  group('Power validation', () {
    test('Accept positive power', () {
      expect(InputValidator.isValidPower(120.5), isTrue);
    });

    test('Accept zero power', () {
      expect(InputValidator.isValidPower(0), isTrue);
    });

    test('Reject negative power', () {
      expect(InputValidator.isValidPower(-50), isFalse);
    });

    test('Reject non-numeric power', () {
      expect(InputValidator.isValidPower('120 W'), isFalse);
    });

    test('Reject infinite power', () {
      expect(InputValidator.isValidPower(double.infinity), isFalse);
    });

    test('Reject NaN power', () {
      expect(InputValidator.isValidPower(double.nan), isFalse);
    });

    test('Reject null power', () {
      expect(InputValidator.isValidPower(null), isFalse);
    });
  });

  // Device state validation
  group('Device state validation', () {
    test('Accept on state', () {
      expect(InputValidator.isValidState('on'), isTrue);
    });

    test('Accept off state', () {
      expect(InputValidator.isValidState('off'), isTrue);
    });

    test('Accept offline state', () {
      expect(InputValidator.isValidState('offline'), isTrue);
    });

    test('Reject invalid state', () {
      expect(InputValidator.isValidState('unknown'), isFalse);
    });
  });

  // Timestamp validation
  group('Timestamp validation', () {
    test('Accept valid timestamp', () {
      expect(InputValidator.isValidTimestamp('2026-11-30T18:00:00Z'), isTrue);
    });

    test('Reject invalid timestamp', () {
      expect(InputValidator.isValidTimestamp('invalid-date'), isFalse);
    });
  });

  // Credential validation
  group('Credential validation', () {
    test('Accept valid username', () {
      expect(InputValidator.isValidUsername('dashboard'), isTrue);
    });

    test('Reject empty username', () {
      expect(InputValidator.isValidUsername(''), isFalse);
    });

    test('Reject invalid username characters', () {
      expect(InputValidator.isValidUsername('user@invalid!'), isFalse);
    });

    test('Accept non-empty password', () {
      expect(InputValidator.isValidPassword('test-password'), isTrue);
    });

    test('Reject empty password', () {
      expect(InputValidator.isValidPassword(''), isFalse);
    });

    test('Reject excessively long password', () {
      expect(
        InputValidator.isValidPassword(List.filled(257, 'a').join()),
        isFalse,
      );
    });
  });

  // Dashboard calculations
  group('Dashboard calculations', () {
    final devices = [
      Device(
        id: 'fridge',
        name: 'Fridge',
        icon: Icons.kitchen,
        watts: 120.0,
        status: 'on',
      ),
      Device(
        id: 'kettle',
        name: 'Kettle',
        icon: Icons.coffee,
        watts: 2000.0,
        status: 'off',
      ),
      Device(id: 'tv', name: 'TV', icon: Icons.tv, watts: 95.0, status: 'on'),
      Device(
        id: 'washer',
        name: 'Washing Machine',
        icon: Icons.local_laundry_service,
        watts: 500.0,
        status: 'offline',
      ),
      Device(
        id: 'laptop',
        name: 'Laptop',
        icon: Icons.laptop,
        watts: 65.0,
        status: 'on',
      ),
    ];

    test('Calculate total household power', () {
      expect(InputValidator.calculateTotalPower(devices), 280.0);
    });

    test('Count active devices', () {
      expect(InputValidator.countActiveDevices(devices), 3);
    });

    test('Empty device list has zero power', () {
      expect(InputValidator.calculateTotalPower([]), 0.0);
    });

    test('Ignore invalid power readings', () {
      final invalidDevices = [
        Device(
          id: 'test',
          name: 'Test device',
          icon: Icons.bolt,
          watts: -100,
          status: 'on',
        ),
      ];

      expect(InputValidator.calculateTotalPower(invalidDevices), 0.0);
    });
  });

  // Authentication interface
  group('Authentication interface', () {
    testWidgets('Display MQTT login screen', (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp());

      expect(find.text('Connect to WattWatch'), findsOneWidget);

      expect(find.text('MQTT Username'), findsOneWidget);

      expect(find.text('MQTT Password'), findsOneWidget);

      expect(find.text('Connect'), findsOneWidget);
    });

    testWidgets('Reject empty password', (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp());

      await tester.ensureVisible(find.text('Connect'));
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid password'), findsOneWidget);
    });
  });
}
