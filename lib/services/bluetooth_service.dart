import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';

enum AppBluetoothState { scanning, connecting, connected, disconnected, error }

class SoilData {
  final double moisture;
  final double temperature;
  final double? ph;
  final double? battery;
  final DateTime timestamp;

  SoilData(this.moisture, this.temperature, {this.ph, this.battery, DateTime? timestamp})
      : timestamp = timestamp ?? DateTime.now();
}

class CropXpertBleService {
  static final CropXpertBleService _instance = CropXpertBleService._internal();
  factory CropXpertBleService() => _instance;
  CropXpertBleService._internal();

  BluetoothConnection? _connection;
  StreamSubscription<BluetoothDiscoveryResult>? _scanSubscription;
  StreamSubscription<Uint8List>? _dataSubscription;

  // Track the name of the device we are currently connected to
  String? connectedDeviceName;

  // Track recent history for charts
  final List<SoilData> recentHistory = [];

  final StreamController<SoilData> _dataStreamController = StreamController<SoilData>.broadcast();
  final StreamController<AppBluetoothState> _stateStreamController = StreamController<AppBluetoothState>.broadcast();

  String _buffer = "";
  
  // HC-class names usually contain HC, BT, or you can use your custom name.
  final List<String> targetDeviceNames = [
    "CropXpert Sensor", 
    "CropXpert UNO",    
    "HC-05",
    "HC-06",
    "BT05"
  ];

  Stream<SoilData> get soilDataStream => _dataStreamController.stream;
  Stream<AppBluetoothState> get stateStream => _stateStreamController.stream;

  // -------------------------------------------------------------------------
  // NEW: DISCOVERY & BONDED DEVICES
  // -------------------------------------------------------------------------

  Future<List<BluetoothDevice>> getPairedDevices() async {
    return await FlutterBluetoothSerial.instance.getBondedDevices();
  }

  Stream<BluetoothDiscoveryResult> startDiscoveryStream() {
    return FlutterBluetoothSerial.instance.startDiscovery();
  }

  Future<void> stopDiscovery() async {
    await FlutterBluetoothSerial.instance.cancelDiscovery();
  }

  // 1. Request Runtime Permissions (Crucial for Android 12+)
  Future<bool> requestPermissions() async {
    try {
      Map<Permission, PermissionStatus> statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();

      return statuses[Permission.bluetoothScan] == PermissionStatus.granted &&
             statuses[Permission.bluetoothConnect] == PermissionStatus.granted;
    } catch (e) {
      print("Error requesting permissions: $e");
      return false;
    }
  }

  // Modified to connect to a specific address
  Future<void> connectToAddress(String address, {String? deviceName}) async {
    _stateStreamController.add(AppBluetoothState.connecting);
    connectedDeviceName = deviceName;
    print("Connecting to target: $address ($deviceName)");

    try {
      _connection = await BluetoothConnection.toAddress(address);
      _stateStreamController.add(AppBluetoothState.connected);
      
      if (_connection != null) {
          _dataSubscription = _connection!.input!.listen((Uint8List data) {
              String decodedString = ascii.decode(data);
              _parseData(decodedString);
          })..onDone(() {
              connectedDeviceName = null;
              _stateStreamController.add(AppBluetoothState.disconnected);
          });
      }
    } catch (e) {
      connectedDeviceName = null;
      print('Error connecting to target: $e');
      _stateStreamController.add(AppBluetoothState.error);
    }
  }

  // Legacy connectToDevice (unused now, but kept for compatibility)
  Future<void> connectToDevice() async {
    bool hasPerms = await requestPermissions();
    if (!hasPerms) {
       _stateStreamController.add(AppBluetoothState.error);
       return;
    }
    // ...
  }

  void _parseData(String chunk) {
    _buffer += chunk;

    while (true) {
      int newlineIndex = _buffer.indexOf('\n');
      if (newlineIndex == -1) {
        // Prevent buffer overflow from accumulated garbage without newlines
        if (_buffer.length > 500) {
          _buffer = _buffer.substring(_buffer.length - 100);
        }
        break;
      }

      String line = _buffer.substring(0, newlineIndex).trim();
      _buffer = _buffer.substring(newlineIndex + 1);

      if (line.isEmpty) continue;

      // 1. Try JSON format in this line
      if (line.contains('{') && line.contains('}')) {
        final start = line.indexOf('{');
        final end = line.indexOf('}', start);
        if (start != -1 && end != -1) {
          final jsonStr = line.substring(start, end + 1);
          try {
            final data = jsonDecode(jsonStr) as Map<String, dynamic>;
            final moisture = (data['moisture'] as num?)?.toDouble();
            final temp = (data['temperature'] as num?)?.toDouble() ?? (data['temp'] as num?)?.toDouble();
            final ph = (data['ph'] as num?)?.toDouble();
            final battery = (data['battery'] as num?)?.toDouble();
            if (moisture != null) {
              final newData = SoilData(moisture, temp ?? 25.0, ph: ph, battery: battery);
              _addHistory(newData);
              _dataStreamController.add(newData);
            }
            continue;
          } catch (_) {
            // Not valid JSON in this segment, fall through
          }
        }
      }

      // 2. Try prefix "S:" format
      if (line.startsWith('S:')) {
        try {
          final packet = line.substring(2).trim();
          final parts = packet.split(',');
          if (parts.length >= 2) {
            double? moisture = double.tryParse(parts[0].trim());
            double? temperature = double.tryParse(parts[1].trim());
            double? ph = parts.length >= 3 ? double.tryParse(parts[2].trim()) : null;
            double? battery = parts.length >= 4 ? double.tryParse(parts[3].trim()) : null;
            if (moisture != null) {
              final newData = SoilData(moisture, temperature ?? 25.0, ph: ph, battery: battery);
              _addHistory(newData);
              _dataStreamController.add(newData);
            }
            continue;
          }
        } catch (_) {
          // Fall through
        }
      }

      // 3. Fallback: Try parsing raw numbers directly!
      // This supports the user's original Arduino code sending `SerialBT.println(soilRaw)`
      try {
        double? rawValue = double.tryParse(line);
        if (rawValue != null) {
          double moisture;
          if (rawValue > 150.0) {
            // Raw analog value from ESP32 analogRead (0 - 4095).
            // Convert to 0-100% moisture where 3200 is dry (0%) and 1100 is wet (100%).
            // Formula: % = (3200 - rawValue) / (3200 - 1100) * 100
            double dryVal = 3200.0;
            double wetVal = 1100.0;
            moisture = ((dryVal - rawValue) / (dryVal - wetVal)) * 100.0;
            moisture = moisture.clamp(0.0, 100.0);
          } else {
            // Already a percentage or close to it
            moisture = rawValue.clamp(0.0, 100.0);
          }

          // Use a default temperature of 25.0 for display
          final newData = SoilData(moisture, 25.0);
          _addHistory(newData);
          _dataStreamController.add(newData);
          continue;
        }
      } catch (_) {
        // Ignore garbage lines
      }
    }
  }

  void _addHistory(SoilData data) {
    recentHistory.add(data);
    // Keep only the last 100 readings to prevent memory growth
    if (recentHistory.length > 100) {
      recentHistory.removeAt(0);
    }
  }

  Future<void> disconnect() async {
    _scanSubscription?.cancel();
    _dataSubscription?.cancel();
    
    if (_connection != null && _connection!.isConnected) {
      await _connection!.close();
    }
    _connection = null;
    
    _stateStreamController.add(AppBluetoothState.disconnected);
  }

  void dispose() {
    disconnect();
    _dataStreamController.close();
    _stateStreamController.close();
  }
}
