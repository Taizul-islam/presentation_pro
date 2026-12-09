import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class PointerDiagnosticItem {
  final DateTime timestamp;
  final PointerDeviceKind kind;
  final int pointerId;
  final Offset position;
  final double radiusMajor;
  final double radiusMinor;
  final double size;
  final double pressure;
  final String stepName;

  PointerDiagnosticItem({
    required this.timestamp,
    required this.kind,
    required this.pointerId,
    required this.position,
    required this.radiusMajor,
    required this.radiusMinor,
    required this.size,
    required this.pressure,
    this.stepName = '',
  });

  String toCsvLine() {
    return '${timestamp.toIso8601String()},$stepName,${kind.name},#$pointerId,(${position.dx.toStringAsFixed(1)};${position.dy.toStringAsFixed(1)}),R_Maj:${radiusMajor.toStringAsFixed(3)},R_Min:${radiusMinor.toStringAsFixed(3)},Size:${size.toStringAsFixed(3)},Press:${pressure.toStringAsFixed(2)}';
  }
}

class PointerDiagnosticDialog extends StatefulWidget {
  const PointerDiagnosticDialog({Key? key}) : super(key: key);

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const PointerDiagnosticDialog(),
    );
  }

  @override
  State<PointerDiagnosticDialog> createState() => _PointerDiagnosticDialogState();
}

class _PointerDiagnosticDialogState extends State<PointerDiagnosticDialog> {
  final List<PointerDiagnosticItem> _logs = [];
  int _currentStepIndex = 0;
  bool _copied = false;

  final List<String> _testSteps = [
    '1. Touch Pen Tip on Board',
    '2. Touch Single Finger',
    '3. Touch Full Open Palm',
    '4. Touch Side of Hand / Pinky',
    '5. Touch Pen Tip + Palm Together',
  ];

  void _recordEvent(PointerEvent event) {
    final double radMajor = event.radiusMajor;
    final double radMinor = event.radiusMinor;
    final double sz = event.size;
    final double press = event.pressure;

    final item = PointerDiagnosticItem(
      timestamp: DateTime.now(),
      kind: event.kind,
      pointerId: event.pointer,
      position: event.localPosition,
      radiusMajor: radMajor,
      radiusMinor: radMinor,
      size: sz,
      pressure: press,
      stepName: _testSteps[_currentStepIndex],
    );

    setState(() {
      _logs.insert(0, item);
      if (_logs.length > 100) {
        _logs.removeLast();
      }
    });
  }

  void _copyLogsToClipboard() {
    if (_logs.isEmpty) return;
    final buffer = StringBuffer();
    buffer.writeln('=== SMARTBOARD POINTER DIAGNOSTIC REPORT ===');
    buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buffer.writeln('Timestamp,Step,Kind,PointerID,Position,RadiusMajor,RadiusMinor,Size,Pressure');
    for (var log in _logs) {
      buffer.writeln(log.toCsvLine());
    }
    Clipboard.setData(ClipboardData(text: buffer.toString()));
    setState(() {
      _copied = true;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _copied = false;
        });
      }
    });
  }

  Widget _buildHardwareStrategyAnalysisCard() {
    if (_logs.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.indigo.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.indigo.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.analytics_outlined, color: Colors.indigoAccent, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Diagnostic Analysis: Waiting for touch events. Perform test 1-5 to reveal optimal smartboard strategy.',
                style: GoogleFonts.poppins(color: Colors.indigo.shade100, fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    final bool hasInvertedStylus = _logs.any((l) => l.kind == PointerDeviceKind.invertedStylus);
    final bool hasMouseEmulation = _logs.any((l) => l.kind == PointerDeviceKind.mouse);
    final bool hasStylus = _logs.any((l) => l.kind == PointerDeviceKind.stylus);
    final bool hasNonZeroRadius = _logs.any((l) => l.radiusMajor > 0.05 || l.size > 0.05);

    final uniquePointers = _logs.map((l) => l.pointerId).toSet().length;
    final bool hasMultiPointerCluster = uniquePointers >= 2;

    String strategyText = '';
    Color statusColor = Colors.amber;
    IconData statusIcon = Icons.stars;

    if (hasInvertedStylus) {
      strategyText = 'STRATEGY: Inverted Stylus Tail Eraser detected. Tail erase is 100% active!';
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle;
    } else if (hasMouseEmulation && hasMultiPointerCluster) {
      strategyText = 'STRATEGY: Windows Smartboard Mouse Cluster (mouse #${_logs.first.pointerId}, $uniquePointers active pointers). 2-Finger / Palm Cluster Erase is 100% ACTIVE!';
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle;
    } else if (hasMultiPointerCluster) {
      strategyText = 'STRATEGY: Multi-Touch Pointer Cluster Detected ($uniquePointers active pointers). 2-Finger / Palm Cluster Erase is 100% ACTIVE!';
      statusColor = Colors.greenAccent;
      statusIcon = Icons.check_circle;
    } else if (hasStylus) {
      strategyText = 'STRATEGY: Active Stylus Digitizer. Stylus-Priority Palm Rejection is active!';
      statusColor = Colors.cyanAccent;
      statusIcon = Icons.edit;
    } else if (hasNonZeroRadius) {
      strategyText = 'STRATEGY: Capacitive Surface Contact ($uniquePointers pointers, R > 0.05). Surface Palm Erase is active!';
      statusColor = Colors.amber;
      statusIcon = Icons.touch_app;
    } else {
      strategyText = 'STRATEGY: Zero-Radius Single-Pointer Digitizer (R=0.000). Use 2-Finger Wiping or Toolbar 🖐️ Duster.';
      statusColor = Colors.orangeAccent;
      statusIcon = Icons.info_outline;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(statusIcon, color: statusColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strategyText,
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF141423) : Colors.grey.shade900;

    return Dialog(
      backgroundColor: bgColor,
      elevation: 24,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 780,
        height: 620,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.troubleshoot, color: Colors.amber, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Smartboard Hardware Pointer Diagnostics',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Perform gestures anywhere inside the test pad below to record raw digitizer events',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Step Selector Bar (Scrollable with Mouse, Touch & Stylus)
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: List.generate(_testSteps.length, (idx) {
                    final isSelected = _currentStepIndex == idx;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _currentStepIndex = idx;
                          });
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.amber
                                : const Color(0xFF262638),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? Colors.amber : Colors.white24,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            _testSteps[idx],
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: isSelected ? Colors.black : Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Live Strategy Outcome Banner
            _buildHardwareStrategyAnalysisCard(),

            const SizedBox(height: 10),

            // Touch Test Surface & Live Event Log Split
            Expanded(
              child: Row(
                children: [
                  // Interactive Test Area
                  Expanded(
                    flex: 4,
                    child: Listener(
                      onPointerDown: _recordEvent,
                      onPointerMove: _recordEvent,
                      onPointerUp: _recordEvent,
                      onPointerCancel: _recordEvent,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.4), width: 1.5),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.touch_app, color: Colors.amber, size: 40),
                              const SizedBox(height: 10),
                              Text(
                                _testSteps[_currentStepIndex],
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Perform this gesture inside this box',
                                style: GoogleFonts.poppins(color: Colors.white54, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Raw Event Stream Log Table
                  Expanded(
                    flex: 5,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  'Live Pointer Stream (${_logs.length})',
                                  style: GoogleFonts.firaCode(
                                    color: Colors.greenAccent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _logs.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.clear_all, size: 14, color: Colors.white54),
                                  label: Text(
                                    'Clear',
                                    style: GoogleFonts.poppins(color: Colors.white54, fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _logs.isEmpty
                                ? Center(
                                    child: Text(
                                      'No touch events captured yet.\nTouch inside the left box to begin.',
                                      style: GoogleFonts.poppins(color: Colors.white38, fontSize: 12),
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.all(8),
                                    itemCount: _logs.length,
                                    itemBuilder: (ctx, i) {
                                      final log = _logs[i];
                                      final isStylus = log.kind == PointerDeviceKind.stylus ||
                                          log.kind == PointerDeviceKind.invertedStylus;

                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 4),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isStylus
                                              ? Colors.indigo.withValues(alpha: 0.25)
                                              : Colors.white.withValues(alpha: 0.04),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${log.kind.name} #${log.pointerId} | R:${log.radiusMajor.toStringAsFixed(2)} | S:${log.size.toStringAsFixed(2)} | P:${log.pressure.toStringAsFixed(2)}',
                                          style: GoogleFonts.firaCode(
                                            color: isStylus ? Colors.cyanAccent : Colors.white.withValues(alpha: 0.87),
                                            fontSize: 10,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Footer Controls
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _logs.isEmpty ? null : _copyLogsToClipboard,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _copied ? Colors.green.shade700 : Colors.amber.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
                  label: Text(
                    _copied ? 'Copied Report!' : 'Copy Diagnostic Report',
                    style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text('Close', style: GoogleFonts.poppins(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
