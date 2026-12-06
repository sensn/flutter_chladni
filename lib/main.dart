import 'dart:async';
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

/// Plate physics equation selector.
enum PlateShape { square, circular }

class _ColorPalette {
  final String name;
  final Color primary;
  final Color secondary;
  final Color background;

  const _ColorPalette({
    required this.name,
    required this.primary,
    required this.secondary,
    required this.background,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  static const int _maxPins = 4;
  static const double _pinHitRadius = 38.0;

  static const _palettes = <_ColorPalette>[
    _ColorPalette(
      name: 'CYBER',
      primary: Color(0xFF00E5FF),
      secondary: Color(0xFFFF2DD2),
      background: Color(0xFF05060F),
    ),
    _ColorPalette(
      name: 'EMBER',
      primary: Color(0xFFFFB300),
      secondary: Color(0xFFFF2A55),
      background: Color(0xFF100507),
    ),
    _ColorPalette(
      name: 'ABYSS',
      primary: Color(0xFF00FFC8),
      secondary: Color(0xFF2962FF),
      background: Color(0xFF030812),
    ),
    _ColorPalette(
      name: 'AURORA',
      primary: Color(0xFF69F0AE),
      secondary: Color(0xFFB388FF),
      background: Color(0xFF050B0E),
    ),
  ];

  ui.FragmentProgram? _program;
  String? _shaderError;

  late final AnimationController _timeCtrl;
  late final AnimationController _paramCtrl;
  late final AnimationController _plateCtrl;   // drives uPlate crossfade
  late final AnimationController _maskCtrl;    // drives uMask fullscreen <-> disk
  late final AnimationController _touchCtrl;   // drives uPointerStrength decay
  late final AnimationController _pinModeCtrl; // drives uPinMode clamp <-> driver
  late final AnimationController _themeCtrl;   // drives smooth palette transitions

  double _fromN = 1, _fromM = 2, _toN = 1, _toM = 2;
  double _n = 1, _m = 2;
  double _morph = 0.6;

  double _fromPlate = 0, _toPlate = 0, _plate = 0;
  double _fromMask = 0, _toMask = 0, _mask = 0;
  double _fromPinMode = 0, _toPinMode = 0, _pinMode = 0;

  int _paletteIndex = 0;
  Color _fromColorA = _palettes[0].primary;
  Color _fromColorB = _palettes[0].secondary;
  Color _fromBg = _palettes[0].background;
  Color _toColorA = _palettes[0].primary;
  Color _toColorB = _palettes[0].secondary;
  Color _toBg = _palettes[0].background;
  Color _curColorA = _palettes[0].primary;
  Color _curColorB = _palettes[0].secondary;
  Color _curBg = _palettes[0].background;

  Offset _pointer = Offset.zero;
  Offset? _lastTapDown;
  final List<Offset> _pins = [];
  int? _draggedPinIndex;

  PlateShape _shape = PlateShape.square;
  bool _circularMask = false;
  bool _stepSliders = false;
  bool _driverPins = false;
  bool _hudVisible = true;

  // Auto-harmonic sweep state
  bool _autoSweep = false;
  int _sweepIndex = 0;
  Timer? _sweepDwellTimer;

  static const _squarePresets = <(String, double, double)>[
    ('1 : 2', 1, 2),
    ('2 : 3', 2, 3),
    ('3 : 5', 3, 5),
    ('1 : 7', 1, 7),
    ('5 : 6', 5, 6),
    ('7 : 9', 7, 9),
  ];

  static const _circlePresets = <(String, double, double)>[
    ('⊙ r1', 0, 1),
    ('r2 m1', 1, 2),
    ('r2 m2', 2, 2),
    ('r3 m3', 3, 3),
    ('r3 m4', 4, 3),
    ('r4 m5', 5, 4),
  ];

  static const _squareSweepSequence = <(double, double)>[
    (1, 2),
    (2, 3),
    (1, 4),
    (3, 4),
    (3, 5),
    (2, 7),
    (1, 7),
    (4, 7),
    (5, 6),
    (5, 8),
    (7, 9),
    (3, 8),
  ];

  static const _circleSweepSequence = <(double, double)>[
    (1, 0),
    (2, 1),
    (2, 2),
    (3, 1),
    (3, 3),
    (3, 4),
    (4, 2),
    (4, 5),
    (5, 3),
    (5, 6),
  ];

  ({double nMin, double nMax, double mMin, double mMax}) get _bounds =>
      _shape == PlateShape.square
          ? (nMin: 1, nMax: 12, mMin: 1, mMax: 12)
          : (nMin: 1, nMax: 5, mMin: 0, mMax: 8);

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
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _autoSweep && mounted) {
          _scheduleNextSweepStep();
        }
      });

    _plateCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final t = Curves.easeInOutCubic.transform(_plateCtrl.value.clamp(0, 1));
        setState(() {
          _plate = ui.lerpDouble(_fromPlate, _toPlate, t) ?? _toPlate;
        });
      });

    _maskCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final t = Curves.easeInOutCubic.transform(_maskCtrl.value.clamp(0, 1));
        setState(() {
          _mask = ui.lerpDouble(_fromMask, _toMask, t) ?? _toMask;
        });
      });

    _pinModeCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final t =
            Curves.easeInOutCubic.transform(_pinModeCtrl.value.clamp(0, 1));
        setState(() {
          _pinMode = ui.lerpDouble(_fromPinMode, _toPinMode, t) ?? _toPinMode;
        });
      });

    _themeCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final t = Curves.easeInOutCubic.transform(_themeCtrl.value.clamp(0, 1));
        setState(() {
          _curColorA = Color.lerp(_fromColorA, _toColorA, t) ?? _toColorA;
          _curColorB = Color.lerp(_fromColorB, _toColorB, t) ?? _toColorB;
          _curBg = Color.lerp(_fromBg, _toBg, t) ?? _toBg;
        });
      });

    _touchCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 0,
    );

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

  void _selectPalette(int index) {
    if (index == _paletteIndex) return;
    final next = _palettes[index];
    setState(() => _paletteIndex = index);

    _fromColorA = _curColorA;
    _fromColorB = _curColorB;
    _fromBg = _curBg;
    _toColorA = next.primary;
    _toColorB = next.secondary;
    _toBg = next.background;

    _themeCtrl.value = 0;
    _themeCtrl.animateTo(1, duration: 600.ms, curve: Curves.easeInOutCubic);
  }

  void _togglePinMode() {
    setState(() => _driverPins = !_driverPins);
    _fromPinMode = _pinMode;
    _toPinMode = _driverPins ? 1.0 : 0.0;
    _pinModeCtrl.value = 0;
    _pinModeCtrl.animateTo(1, duration: 500.ms, curve: Curves.easeInOutCubic);
  }

  void _toggleAutoSweep() {
    setState(() => _autoSweep = !_autoSweep);
    _sweepDwellTimer?.cancel();
    if (_autoSweep) {
      _advanceSweep();
    }
  }

  void _stopAutoSweep() {
    if (!_autoSweep) return;
    _sweepDwellTimer?.cancel();
    setState(() => _autoSweep = false);
  }

  void _scheduleNextSweepStep() {
    _sweepDwellTimer?.cancel();
    _sweepDwellTimer = Timer(const Duration(milliseconds: 650), () {
      if (_autoSweep && mounted) {
        _advanceSweep();
      }
    });
  }

  void _advanceSweep() {
    final seq = _shape == PlateShape.square
        ? _squareSweepSequence
        : _circleSweepSequence;
    _sweepIndex = (_sweepIndex + 1) % seq.length;
    final (nextN, nextM) = seq[_sweepIndex];
    _animateMode(nextN, nextM, duration: const Duration(milliseconds: 2200));
  }

  void _animateMode(
    double n,
    double m, {
    Duration duration = const Duration(milliseconds: 1200),
  }) {
    _fromN = _n;
    _fromM = _m;
    _toN = n;
    _toM = m;
    _paramCtrl.value = 0;
    _paramCtrl.animateTo(1, duration: duration, curve: Curves.easeInOutCubic);
  }

  void _setMode(double n, double m) {
    _stopAutoSweep();
    _animateMode(n, m);
  }

  int? _findPinNear(Offset pos) {
    int? closestIdx;
    double closestDist = _pinHitRadius;
    for (int i = 0; i < _pins.length; i++) {
      final dist = (_pins[i] - pos).distance;
      if (dist < closestDist) {
        closestDist = dist;
        closestIdx = i;
      }
    }
    return closestIdx;
  }

  void _onPointerDown(Offset localPosition) {
    final hitPin = _findPinNear(localPosition);
    if (hitPin != null) {
      setState(() {
        _draggedPinIndex = hitPin;
        _pins[hitPin] = localPosition;
      });
      _touchCtrl.value = 0.0;
    } else {
      _draggedPinIndex = null;
      _pointer = localPosition;
      _touchCtrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
      );
    }
  }

  void _onPointerMove(Offset localPosition) {
    if (_draggedPinIndex != null && _draggedPinIndex! < _pins.length) {
      setState(() {
        _pins[_draggedPinIndex!] = localPosition;
      });
    } else {
      _pointer = localPosition;
      if (_touchCtrl.value < 1.0) {
        _touchCtrl.animateTo(
          1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
        );
      }
    }
  }

  void _onPointerRelease() {
    if (_draggedPinIndex != null) {
      setState(() => _draggedPinIndex = null);
    }
    _touchCtrl.animateTo(
      0.0,
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
    );
  }

  void _togglePinAt(Offset pos) {
    setState(() {
      _draggedPinIndex = null;
      final existingIdx = _findPinNear(pos);
      if (existingIdx != null) {
        _pins.removeAt(existingIdx);
      } else {
        if (_pins.length >= _maxPins) {
          _pins.removeAt(0);
        }
        _pins.add(pos);
      }
    });
  }

  void _clearPins() {
    setState(() {
      _draggedPinIndex = null;
      _pins.clear();
    });
  }

  void _setMask(bool circular) {
    if (circular == _circularMask) return;
    setState(() => _circularMask = circular);
    _fromMask = _mask;
    _toMask = circular ? 1.0 : 0.0;
    _maskCtrl.value = 0;
    _maskCtrl.animateTo(1, duration: 600.ms, curve: Curves.easeInOutCubic);
  }

  void _setPlate(PlateShape shape) {
    if (shape == _shape) return;
    final isCirc = shape == PlateShape.circular;
    setState(() {
      _shape = shape;
      _sweepIndex = 0;
    });

    _fromPlate = _plate;
    _toPlate = isCirc ? 1.0 : 0.0;
    _plateCtrl.value = 0;
    _plateCtrl.animateTo(1, duration: 800.ms, curve: Curves.easeInOutCubic);

    _setMask(isCirc);

    if (_autoSweep) {
      _sweepDwellTimer?.cancel();
      _advanceSweep();
    } else {
      final b = _bounds;
      final clampedN = _n.clamp(b.nMin, b.nMax).toDouble();
      final clampedM = _m.clamp(b.mMin, b.mMax).toDouble();
      _animateMode(
        _stepSliders ? clampedN.roundToDouble() : clampedN,
        _stepSliders ? clampedM.roundToDouble() : clampedM,
      );
    }
  }

  void _toggleStepSliders() {
    _stopAutoSweep();
    setState(() {
      _stepSliders = !_stepSliders;
      if (_stepSliders) {
        _n = _fromN = _toN = _n.roundToDouble();
        _m = _fromM = _toM = _m.roundToDouble();
      }
    });
  }

  void _randomize() {
    final b = _bounds;
    int r(int max) => 1 + math.Random().nextInt(max);
    double nextN, nextM;
    if (_shape == PlateShape.square) {
      do {
        nextN = r(b.nMax.toInt()).toDouble();
        nextM = r(b.mMax.toInt()).toDouble();
      } while (nextN == nextM);
    } else {
      nextN = b.nMin + math.Random().nextInt(b.nMax.toInt());
      nextM = math.Random().nextInt(b.mMax.toInt() + 1).toDouble();
    }
    _setMode(nextN, nextM);
  }

  @override
  void dispose() {
    _sweepDwellTimer?.cancel();
    _timeCtrl.dispose();
    _paramCtrl.dispose();
    _plateCtrl.dispose();
    _maskCtrl.dispose();
    _pinModeCtrl.dispose();
    _themeCtrl.dispose();
    _touchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _curBg,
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
            Positioned.fill(
              child: MouseRegion(
                cursor: _draggedPinIndex != null
                    ? SystemMouseCursors.grabbing
                    : SystemMouseCursors.precise,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTapDown: (d) => _lastTapDown = d.localPosition,
                  onDoubleTap: () {
                    if (_lastTapDown != null) _togglePinAt(_lastTapDown!);
                  },
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (e) => _onPointerDown(e.localPosition),
                    onPointerMove: (e) => _onPointerMove(e.localPosition),
                    onPointerUp: (_) => _onPointerRelease(),
                    onPointerCancel: (_) => _onPointerRelease(),
                    child: _buildCanvas(),
                  ),
                ),
              ),
            ),
          Positioned.fill(child: _buildOverlay()),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _timeCtrl,
        _paramCtrl,
        _plateCtrl,
        _maskCtrl,
        _pinModeCtrl,
        _themeCtrl,
        _touchCtrl,
      ]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final shader = _program!.fragmentShader()
              ..setFloat(0, constraints.maxWidth)
              ..setFloat(1, constraints.maxHeight)
              ..setFloat(2, _timeCtrl.value * 86400)
              ..setFloat(3, _n)
              ..setFloat(4, _m)
              ..setFloat(5, _morph)
              ..setFloat(6, _plate)
              ..setFloat(7, _mask)
              ..setFloat(8, _pointer.dx)
              ..setFloat(9, _pointer.dy)
              ..setFloat(10, _touchCtrl.value)
              ..setFloat(11, _pins.length.toDouble());

            for (int i = 0; i < _maxPins; i++) {
              final pin = i < _pins.length ? _pins[i] : Offset.zero;
              shader.setFloat(12 + i * 2, pin.dx);
              shader.setFloat(13 + i * 2, pin.dy);
            }

            shader
              ..setFloat(20, (_draggedPinIndex ?? -1).toDouble())
              ..setFloat(21, _pinMode)
              // uColorA (float 22..24)
              ..setFloat(22, _curColorA.r)
              ..setFloat(23, _curColorA.g)
              ..setFloat(24, _curColorA.b)
              // uColorB (float 25..27)
              ..setFloat(25, _curColorB.r)
              ..setFloat(26, _curColorB.g)
              ..setFloat(27, _curColorB.b)
              // uBg (float 28..30)
              ..setFloat(28, _curBg.r)
              ..setFloat(29, _curBg.g)
              ..setFloat(30, _curBg.b);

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
    final isCircle = _shape == PlateShape.circular;
    final modeText = isCircle
        ? 'mode J_${_m.toStringAsFixed(_stepSliders ? 0 : 1)}(k_${_n.toStringAsFixed(_stepSliders ? 0 : 1)}r)·cos(mθ)'
        : 'mode ${_n.toStringAsFixed(2)} : ${_m.toStringAsFixed(2)}';
    final statusSuffix =
        _autoSweep ? 'auto-harmonic sweep' : 'double-tap pin · drag to slide';

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                if (_hudVisible) ...[
                  Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [_curColorA, _curColorB],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          isCircle ? Icons.circle_outlined : Icons.crop_square,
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
                      ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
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
                            .fadeIn(duration: 400.ms)
                            .shimmer(duration: 1200.ms, color: _curColorA),
                        Text(
                          '$modeText  ·  $statusSuffix',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _autoSweep
                                ? _curColorA.withValues(alpha: 0.9)
                                : Colors.white.withValues(alpha: 0.5),
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_pins.isNotEmpty) ...[
                    TextButton.icon(
                      onPressed: _clearPins,
                      icon: const Icon(Icons.push_pin_outlined, size: 16),
                      label: Text('CLEAR (${_pins.length})'),
                      style: TextButton.styleFrom(
                        foregroundColor: _curColorB,
                        backgroundColor: _curColorB.withValues(alpha: 0.14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ).animate().fadeIn(duration: 200.ms).scale(),
                    const SizedBox(width: 8),
                  ],
                  IconButton.filledTonal(
                    onPressed: _randomize,
                    tooltip: 'Randomize Mode',
                    icon: const Icon(Icons.casino),
                  ),
                  const SizedBox(width: 8),
                ] else
                  const Spacer(),
                // Collapsible HUD toggle button (always accessible)
                IconButton.filledTonal(
                  onPressed: () => setState(() => _hudVisible = !_hudVisible),
                  tooltip: _hudVisible ? 'Hide Controls' : 'Show Controls',
                  style: IconButton.styleFrom(
                    backgroundColor: _hudVisible
                        ? null
                        : Colors.white.withValues(alpha: 0.08),
                  ),
                  icon: Icon(
                    _hudVisible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: IgnorePointer(child: SizedBox.expand())),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: _hudVisible
                ? _buildPanel()
                : const SizedBox.shrink(key: ValueKey('hidden-hud')),
          ),
        ],
      ),
    );
  }

  Widget _buildPanel() {
    final b = _bounds;
    final isCircle = _shape == PlateShape.circular;
    final presets = isCircle ? _circlePresets : _squarePresets;

    return ClipRRect(
      key: const ValueKey('visible-hud'),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ---- Color Palette Selector Row ----
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: List.generate(_palettes.length, (i) {
                  final pal = _palettes[i];
                  final selected = i == _paletteIndex;
                  return GestureDetector(
                    onTap: () => _selectPalette(i),
                    child: AnimatedContainer(
                      duration: 250.ms,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? pal.primary.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? pal.primary
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [pal.primary, pal.secondary],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            pal.name,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              color: selected ? Colors.white : Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              // ---- Mode & Physics Toggles ----
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _toggleButton(
                    'SQUARE',
                    Icons.crop_square,
                    _shape == PlateShape.square,
                    () => _setPlate(PlateShape.square),
                  ),
                  _toggleButton(
                    'CIRCULAR',
                    Icons.circle_outlined,
                    _shape == PlateShape.circular,
                    () => _setPlate(PlateShape.circular),
                  ),
                  _toggleButton(
                    _circularMask ? 'DISK RIM' : 'FULLSCREEN',
                    _circularMask ? Icons.vignette : Icons.fullscreen,
                    _circularMask,
                    () => _setMask(!_circularMask),
                  ),
                  _toggleButton(
                    _stepSliders ? 'STEP' : 'SMOOTH',
                    _stepSliders ? Icons.stairs : Icons.tune,
                    _stepSliders,
                    _toggleStepSliders,
                  ),
                  _toggleButton(
                    'SWEEP',
                    Icons.waves,
                    _autoSweep,
                    _toggleAutoSweep,
                  ),
                  _toggleButton(
                    _driverPins ? 'PIN: DRIVER' : 'PIN: CLAMP',
                    _driverPins ? Icons.wifi_tethering : Icons.push_pin,
                    _driverPins,
                    _togglePinMode,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // ---- Harmonic Mode Presets ----
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < presets.length; i++)
                    KeyedSubtree(
                      key: ValueKey('$_shape-preset-$i'),
                      child: _presetChip(presets[i], i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSlider(
                label: isCircle ? 'RAD' : 'N',
                value: _n,
                min: b.nMin,
                max: b.nMax,
                discrete: _stepSliders,
                onChanged: (v) {
                  _stopAutoSweep();
                  setState(() {
                    _n = _fromN = _toN = v;
                  });
                },
              ),
              _buildSlider(
                label: isCircle ? 'ANG' : 'M',
                value: _m,
                min: b.mMin,
                max: b.mMax,
                discrete: _stepSliders,
                onChanged: (v) {
                  _stopAutoSweep();
                  setState(() {
                    _m = _fromM = _toM = v;
                  });
                },
              ),
              _buildSlider(
                label: 'MORPH',
                value: _morph,
                min: 0,
                max: 1,
                discrete: false,
                onChanged: (v) => setState(() => _morph = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetChip((String, double, double) preset, int i) {
    final (label, n, m) = preset;
    final active = (n - _toN).abs() < 0.01 && (m - _toM).abs() < 0.01;
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      ),
      backgroundColor: active
          ? _curColorA.withValues(alpha: 0.25)
          : Colors.white.withValues(alpha: 0.05),
      side: BorderSide(
        color: active ? _curColorA : Colors.white.withValues(alpha: 0.15),
      ),
      onPressed: () => _setMode(n, m),
    );
  }

  Widget _toggleButton(
    String label,
    IconData icon,
    bool active,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 250.ms,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: active
              ? LinearGradient(colors: [_curColorA, _curColorB])
              : null,
          color: active ? null : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? Colors.transparent
                : Colors.white.withValues(alpha: 0.15),
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: _curColorA.withValues(alpha: 0.3),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: active ? Colors.black : Colors.white.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: active ? Colors.black : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required bool discrete,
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
            divisions: discrete ? (max - min).toInt() : null,
            activeColor: _curColorA,
            inactiveColor: Colors.white.withValues(alpha: 0.12),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            value.toStringAsFixed(discrete ? 0 : 2),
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
