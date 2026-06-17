import 'package:flutter/material.dart';
import '../services/translation_service.dart';
import '../services/bluetooth_service.dart';
import '../theme/app_theme.dart';
import 'dart:ui';
import 'dart:async';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

class SensorsScreen extends StatefulWidget {
  final String language;
  const SensorsScreen({super.key, required this.language});

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  final CropXpertBleService _bluetoothService = CropXpertBleService();
  AppBluetoothState _connectionState = AppBluetoothState.disconnected;
  SoilData? _latestSoilData;

  @override
  void initState() {
    super.initState();

    _bluetoothService.stateStream.listen((state) {
      setState(() {
        _connectionState = state;
      });
    });

    _bluetoothService.soilDataStream.listen((data) {
      setState(() {
        _latestSoilData = data;
      });
    });
  }

  @override
  void dispose() {
    _bluetoothService.dispose();
    super.dispose();
  }

  Future<void> _startSensorConnection() async {
    bool hasPermission = await _bluetoothService.requestPermissions();
    if (!hasPermission) return;

    if (!mounted) return;
    _showDevicePicker(context);
  }

  void _showDevicePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _DevicePickerSheet(
        bluetoothService: _bluetoothService,
        onDeviceSelected: (device) {
          Navigator.pop(context);
          _bluetoothService.connectToAddress(
            device.address!,
            deviceName: device.name,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = _connectionState == AppBluetoothState.connected;
    final moisture = _latestSoilData?.moisture;
    final temperature = _latestSoilData?.temperature;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          TranslationService.translate('field_sensors', widget.language),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.natureGreen.withValues(alpha: 0.8),
              AppTheme.skyBlue.withValues(alpha: 0.9),
              const Color(0xFF1A237E), // Deep indigo
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 25),
                if (isConnected && moisture != null && temperature != null) ...[
                  _buildMainScore(moisture, temperature),
                  const SizedBox(height: 25),
                  _buildSensorGrid(moisture, temperature),
                  const SizedBox(height: 25),
                  _buildLiveTrendCard(),
                ] else
                  _buildDisconnectedPlaceholder(),
                const SizedBox(height: 30),
                _buildControls(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDisconnectedPlaceholder() {
    bool isError = _connectionState == AppBluetoothState.error;
    return _buildGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.bluetooth_disabled_rounded,
              size: 80,
              color: isError ? Colors.redAccent.withValues(alpha: 0.7) : Colors.white54,
            ),
            const SizedBox(height: 20),
            Text(
              isError 
                ? "Connection Error"
                : TranslationService.translate(
                    'sensor_not_connected',
                    widget.language,
                  ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isError
                ? "Please check Bluetooth permissions and ensure the sensor is paired in your phone settings."
                : TranslationService.translate(
                    'sensor_connect_instruction',
                    widget.language,
                  ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              TranslationService.translate('sensor_overview', widget.language),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color:
                        _connectionState == AppBluetoothState.connected
                        ? Colors.greenAccent
                        : (_connectionState == AppBluetoothState.scanning || _connectionState == AppBluetoothState.connecting)
                            ? Colors.orangeAccent
                            : Colors.redAccent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color:
                            (_connectionState == AppBluetoothState.connected
                                    ? Colors.greenAccent
                                    : (_connectionState == AppBluetoothState.scanning || _connectionState == AppBluetoothState.connecting)
                                        ? Colors.orangeAccent
                                        : Colors.redAccent)
                                .withValues(alpha: 0.5),
                        blurRadius: 5,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _connectionState == AppBluetoothState.connected
                      ? "LIVE DATA"
                      : (_connectionState == AppBluetoothState.scanning || _connectionState == AppBluetoothState.connecting)
                          ? "SEARCHING..."
                          : _connectionState == AppBluetoothState.error
                              ? "ERROR"
                              : "DISCONNECTED",
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        IconButton(
          onPressed: () {},
          icon: const Icon(
            Icons.settings_input_component,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildMainScore(double moisture, double temperature) {
    // Soil health index calculation updated:
    // Optimal moisture: 40-70%
    // Optimal temp (DS18B20): 18-32°C
    double moistureScore = (1 - (moisture - 55).abs() / 45).clamp(0, 1);
    double tempScore = (1 - (temperature - 25).abs() / 15).clamp(0, 1);
    double healthIndex = (moistureScore * 0.6 + tempScore * 0.4) * 100;

    return _buildGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 100,
                  height: 100,
                  child: CircularProgressIndicator(
                    value: healthIndex / 100,
                    strokeWidth: 10,
                    backgroundColor: Colors.white10,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
                Text(
                  "${healthIndex.toInt()}%",
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "SOIL HEALTH INDEX",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    healthIndex > 70 ? "OPTIMAL" : "NEEDS ATTENTION",
                    style: TextStyle(
                      color: healthIndex > 70
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Conditions are perfect for sustainable growth.",
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSensorGrid(double moisture, double temperature) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 15,
      crossAxisSpacing: 15,
      childAspectRatio: 1.4,
      children: [
        _buildStatTile(
          TranslationService.translate('moisture', widget.language),
          "${moisture.toStringAsFixed(1)}%",
          Icons.water_drop,
          Colors.blueAccent,
        ),
        _buildStatTile(
          TranslationService.translate('temperature', widget.language),
          temperature <= -50.0 ? "Err" : "${temperature.toStringAsFixed(1)}°C",
          Icons.thermostat,
          temperature <= -50.0 ? Colors.redAccent : Colors.orangeAccent,
        ),
      ],
    );
  }

  Widget _buildStatTile(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return _buildGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                color: Colors.white60,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveTrendCard() {
    return _buildGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "MOISTURE TREND",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "LAST 24H",
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 100,
              width: double.infinity,
              child: CustomPaint(painter: TrendLinePainter()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: _connectionState == AppBluetoothState.connected
                ? _bluetoothService.disconnect
                : _startSensorConnection,
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  _connectionState == AppBluetoothState.connected
                  ? Colors.white10
                  : Colors.white,
              foregroundColor:
                  _connectionState == AppBluetoothState.connected
                  ? Colors.white
                  : AppTheme.natureGreen,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _connectionState == AppBluetoothState.connected
                      ? Icons.bluetooth_disabled
                      : (_connectionState == AppBluetoothState.scanning || _connectionState == AppBluetoothState.connecting)
                          ? Icons.bluetooth_searching
                          : Icons.bluetooth,
                ),
                const SizedBox(width: 10),
                Text(
                  _connectionState == AppBluetoothState.connected
                      ? TranslationService.translate(
                          'disconnect_sensor',
                          widget.language,
                        )
                      : (_connectionState == AppBluetoothState.scanning || _connectionState == AppBluetoothState.connecting)
                          ? "Connecting..."
                          : TranslationService.translate(
                              'connect_sensor',
                              widget.language,
                            ),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DevicePickerSheet extends StatefulWidget {
  final CropXpertBleService bluetoothService;
  final Function(BluetoothDevice) onDeviceSelected;

  const _DevicePickerSheet({
    required this.bluetoothService,
    required this.onDeviceSelected,
  });

  @override
  State<_DevicePickerSheet> createState() => _DevicePickerSheetState();
}

class _DevicePickerSheetState extends State<_DevicePickerSheet> {
  List<BluetoothDevice> _pairedDevices = [];
  final List<BluetoothDiscoveryResult> _discoveryResults = [];
  bool _isSearching = true;
  StreamSubscription? _discoverySubscription;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final paired = await widget.bluetoothService.getPairedDevices();
    setState(() {
      _pairedDevices = paired;
    });

    _discoverySubscription = widget.bluetoothService.startDiscoveryStream().listen((r) {
      if (!mounted) return;
      setState(() {
        final existingIndex = _discoveryResults.indexWhere((element) => element.device.address == r.device.address);
        if (existingIndex != -1) {
          _discoveryResults[existingIndex] = r;
        } else {
          _discoveryResults.add(r);
        }
      });
    });

    Future.delayed(const Duration(seconds: 10), () {
      if (mounted) {
        setState(() => _isSearching = false);
        _discoverySubscription?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _discoverySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: BoxDecoration(
        color: const Color(0xFF1A237E).withValues(alpha: 0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            "SELECT SENSOR",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_pairedDevices.isNotEmpty) ...[
                  const _SectionHeader(title: "PAIRED DEVICES"),
                  ..._pairedDevices.map((d) => _DeviceTile(
                    device: d,
                    onTap: () => widget.onDeviceSelected(d),
                  )),
                  const SizedBox(height: 20),
                ],
                _SectionHeader(
                  title: "OTHER DEVICES",
                  trailing: _isSearching 
                    ? const SizedBox(
                        width: 12, 
                        height: 12, 
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70)
                      ) 
                    : null,
                ),
                if (_discoveryResults.isEmpty && !_isSearching)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text("No new devices found", style: TextStyle(color: Colors.white38)),
                    ),
                  )
                else
                  ..._discoveryResults
                    .where((r) => !_pairedDevices.any((pd) => pd.address == r.device.address))
                    .map((r) => _DeviceTile(
                      device: r.device,
                      onTap: () => widget.onDeviceSelected(r.device),
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final BluetoothDevice device;
  final VoidCallback onTap;
  const _DeviceTile({required this.device, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white10),
      ),
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: Colors.white10,
          child: Icon(Icons.bluetooth, color: Colors.white70),
        ),
        title: Text(
          device.name ?? "Unknown Device",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          device.address,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white24),
      ),
    );
  }
}


class TrendLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final shadowPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final path = Path();
    final points = [
      Offset(0, size.height * 0.7),
      Offset(size.width * 0.2, size.height * 0.5),
      Offset(size.width * 0.4, size.height * 0.8),
      Offset(size.width * 0.6, size.height * 0.3),
      Offset(size.width * 0.8, size.height * 0.4),
      Offset(size.width, size.height * 0.2),
    ];

    path.moveTo(points[0].dx, points[0].dy);
    for (var i = 1; i < points.length; i++) {
      path.quadraticBezierTo(
        points[i - 1].dx + (points[i].dx - points[i - 1].dx) / 2,
        points[i - 1].dy,
        (points[i - 1].dx + points[i].dx) / 2,
        (points[i - 1].dy + points[i].dy) / 2,
      );
    }
    path.lineTo(points.last.dx, points.last.dy);

    canvas.drawPath(path, shadowPaint);
    canvas.drawPath(path, paint);

    // Add glowing dots
    final dotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(points.last, 5, dotPaint);
    canvas.drawCircle(
      points.last,
      10,
      Paint()..color = Colors.white.withValues(alpha: 0.3),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
