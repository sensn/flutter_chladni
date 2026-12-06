import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

void main() => runApp(const ChladniApp());

class ChladniApp extends StatelessWidget {
  const ChladniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chladni · Next-Gen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00E5FF),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF05060F),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  ui.FragmentProgram? _program;
  String? _shaderError;

  late final AnimationController _timeCtrl;
  late final AnimationController _paramCtrl;
  double _fromN = 1, _fromM = 2, _toN = 1, _toM = 2;
  double _n = 1, _m = 2;
  double _morph = 0.6;

  static const _presets = <(String, double, double)>[
    ('1 : 2', 1, 2),
    ('2 : 3', 2, 3),
    ('3 : 5', 3, 5),
    ('1 : 7', 1, 7),
    ('5 : 6', 5, 6),
    ('7 : 9', 7, 9),
  ];

  @override
  void initState() {
    super.initState();
    _timeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(days: 1),
    )..repeat();

    _paramCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final t = Curves.easeInOutCubic.transform(_paramCtrl.value.clamp(0, 1));
        setState(() {
          _n = ui.lerpDouble(_fromN, _toN, t) ?? _toN;
          _m = ui.lerpDouble(_fromM, _toM, t) ?? _toM;
        });
      });

    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      final prog = await ui.FragmentProgram.fromAsset('shaders/chladni.frag');
      if (mounted) setState(() => _program = prog);
    } catch (e, st) {
      debugPrint('SHADER LOAD ERROR: $e\n$st');
      if (mounted) setState(() => _shaderError = e.toString());
    }
  }

  void _setMode(double n, double m) {
    _fromN = _n;
    _fromM = _m;
    _toN = n;
    _toM = m;
    _paramCtrl.value = 0;
    _paramCtrl.animateTo(1, duration: 1200.ms, curve: Curves.easeInOutCubic);
  }

  void _randomize() {
    int r(int max) => 1 + math.Random().nextInt(max);
    double nextN, nextM;
    do {
      nextN = r(9).toDouble();
      nextM = r(9).toDouble();
    } while (nextN == nextM); // Avoid n == m where cos(n*x)*cos(m*y) - cos(m*x)*cos(n*y) == 0 everywhere
    _setMode(nextN, nextM);
  }

  @override
  void dispose() {
    _timeCtrl.dispose();
    _paramCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          if (_shaderError != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _shaderError!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            )
          else if (_program == null)
            const Center(child: CircularProgressIndicator())
          else
            Positioned.fill(child: _buildCanvas()),
          Positioned.fill(child: _buildOverlay()),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: Listenable.merge([_timeCtrl, _paramCtrl]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final shader = _program!.fragmentShader()
              ..setFloat(0, constraints.maxWidth)
              ..setFloat(1, constraints.maxHeight)
              ..setFloat(2, _timeCtrl.value * 86400)
              ..setFloat(3, _n)
              ..setFloat(4, _m)
              ..setFloat(5, _morph);

            return CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _ChladniPainter(shader),
            );
          },
        );
      },
    );
  }

  Widget _buildOverlay() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00E5FF), Color(0xFFFF2DD2)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.graphic_eq,
                        color: Colors.black,
                        size: 20,
                      ),
                    )
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.12, 1.12),
                      duration: 900.ms,
                      curve: Curves.easeInOut,
                    )
                    .animate()
                    .fadeIn(duration: 400.ms),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                          'CHLADNI PLATE',
                          style: Theme.of(context).textTheme.titleMedium!
                              .copyWith(
                                letterSpacing: 4,
                                fontWeight: FontWeight.w800,
                              ),
                        )
                        .animate()
                        .fadeIn(duration: 500.ms)
                        .slideX(begin: -0.2, curve: Curves.easeOut)
                        .then(delay: 300.ms)
                        .shimmer(duration: 1200.ms, color: Colors.cyanAccent),
                    Text(
                      'mode ${_n.toStringAsFixed(2)} : ${_m.toStringAsFixed(2)}  ·  resonance field',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ).animate().fadeIn(delay: 300.ms),
                  ],
                ),
                const Spacer(),
                IconButton.filledTonal(
                      onPressed: _randomize,
                      icon: const Icon(Icons.casino),
                    )
                    .animate()
                    .fadeIn(delay: 600.ms)
                    .scale(delay: 600.ms, curve: Curves.elasticOut),
              ],
            ),
          ),
          const Spacer(),
          _buildPanel(),
        ],
      ),
    );
  }

  Widget _buildPanel() {
    final glass = BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: glass,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: List.generate(_presets.length, (i) {
                  final (label, n, m) = _presets[i];
                  final active =
                      (n - _toN).abs() < 0.01 && (m - _toM).abs() < 0.01;
                  return ActionChip(
                        label: Text(
                          label,
                          style: const TextStyle(
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        backgroundColor: active
                            ? Colors.cyanAccent.withValues(alpha: 0.25)
                            : Colors.white.withValues(alpha: 0.05),
                        side: BorderSide(
                          color: active
                              ? Colors.cyanAccent
                              : Colors.white.withValues(alpha: 0.15),
                        ),
                        onPressed: () => _setMode(n, m),
                      )
                      .animate()
                      .fadeIn(delay: (700 + i * 60).ms)
                      .slideY(
                        begin: 0.2,
                        delay: (700 + i * 60).ms,
                        curve: Curves.easeOutBack,
                      );
                }),
              ),
              const SizedBox(height: 16),
              _buildSlider(
                label: 'N',
                value: _n,
                min: 1,
                max: 12,
                onChanged: (v) => setState(() {
                  _n = _fromN = _toN = v;
                }),
              ),
              _buildSlider(
                label: 'M',
                value: _m,
                min: 1,
                max: 12,
                onChanged: (v) => setState(() {
                  _m = _fromM = _toM = v;
                }),
              ),
              _buildSlider(
                label: 'MORPH',
                value: _morph,
                min: 0,
                max: 1,
                onChanged: (v) => setState(() => _morph = v),
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .slideY(begin: 1, duration: 600.ms, curve: Curves.easeOutBack)
        .fadeIn(duration: 400.ms);
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: const Color(0xFF00E5FF),
            inactiveColor: Colors.white.withValues(alpha: 0.12),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            value.toStringAsFixed(2),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.6),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChladniPainter extends CustomPainter {
  final ui.FragmentShader shader;

  _ChladniPainter(this.shader);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _ChladniPainter oldDelegate) => true;
}
