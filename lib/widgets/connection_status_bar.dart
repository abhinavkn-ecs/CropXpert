import 'package:flutter/material.dart';
import '../services/bluetooth_service.dart';

class ConnectionStatusBar extends StatelessWidget {
  final AppBluetoothState connectionState;

  const ConnectionStatusBar({super.key, required this.connectionState});

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    String statusText;
    IconData statusIcon;

    switch (connectionState) {
      case AppBluetoothState.connected:
        backgroundColor = Colors.green;
        statusText = 'Sensor Connected';
        statusIcon = Icons.bluetooth_connected;
        break;
      case AppBluetoothState.scanning:
      case AppBluetoothState.connecting:
        backgroundColor = Colors.orange;
        statusText = 'Connecting...';
        statusIcon = Icons.bluetooth_searching;
        break;
      case AppBluetoothState.disconnected:
      case AppBluetoothState.error:
        backgroundColor = Colors.redAccent;
        statusText = 'Not Connected';
        statusIcon = Icons.bluetooth_disabled;
        break;
    }

    return Container(
      width: double.infinity,
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: SafeArea(
        bottom: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(statusIcon, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(
              statusText,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
