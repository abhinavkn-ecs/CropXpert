import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/bluetooth_service.dart';
import '../theme/app_theme.dart';

class SensorHistoryChart extends StatelessWidget {
  final List<SoilData> history;

  const SensorHistoryChart({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: const Center(
          child: Text(
            'No sensor data available yet.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    // Generate spots for Moisture
    final List<FlSpot> moistureSpots = [];
    final List<FlSpot> phSpots = [];
    
    // We'll map time to X axis (e.g., minutes passed since first reading)
    final startTime = history.first.timestamp;
    
    for (int i = 0; i < history.length; i++) {
      final data = history[i];
      final x = data.timestamp.difference(startTime).inSeconds.toDouble() / 60.0; // minutes
      
      moistureSpots.add(FlSpot(x, data.moisture));
      if (data.ph != null) {
        phSpots.add(FlSpot(x, data.ph!));
      }
    }

    return Container(
      height: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sensor History (Recent)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.natureGreen,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: 10, // show roughly every 10 min
                      getTitlesWidget: (value, meta) {
                        final time = startTime.add(Duration(minutes: value.toInt()));
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            DateFormat.Hm().format(time),
                            style: const TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(fontSize: 10, color: Colors.grey),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minX: moistureSpots.first.x,
                maxX: moistureSpots.last.x,
                minY: 0,
                maxY: 100, // Moisture is 0-100
                lineBarsData: [
                  // Moisture Line
                  LineChartBarData(
                    spots: moistureSpots,
                    isCurved: true,
                    color: Colors.blueAccent,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.blueAccent.withValues(alpha: 0.2),
                    ),
                  ),
                  // pH Line (scaled to fit 0-100 chart, e.g. pH * 10)
                  if (phSpots.isNotEmpty)
                    LineChartBarData(
                      spots: phSpots.map((s) => FlSpot(s.x, s.y * 10)).toList(),
                      isCurved: true,
                      color: Colors.orangeAccent,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegend(Colors.blueAccent, 'Moisture %'),
              const SizedBox(width: 16),
              if (phSpots.isNotEmpty)
                _buildLegend(Colors.orangeAccent, 'pH Level (×10)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}
