import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

late List<CameraDescription> cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  cameras = await availableCameras();
  runApp(const MagnifierApp());
}

class MagnifierApp extends StatelessWidget {
  const MagnifierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Magnifier',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const MagnifierPage(),
    );
  }
}

class MagnifierPage extends StatefulWidget {
  const MagnifierPage({super.key});

  @override
  State<MagnifierPage> createState() => _MagnifierPageState();
}

class _MagnifierPageState extends State<MagnifierPage>
    with WidgetsBindingObserver {
  CameraController? _controller;

  // Persisted state
  double _zoom = 1.0;
  bool _torch = false;
  double _brightness = 0.8;
  File? _frozen;
  int _quarterTurns = 0; // view rotation, 0-3 x 90° clockwise

  // Runtime-only
  double _minZoom = 1.0;
  double _maxZoom = 4.0;
  double _baseZoom = 1.0;
  bool _ready = false;
  bool _uiHidden = false;
  String? _error;

  static const _kZoom = 'zoom';
  static const _kTorch = 'torch';
  static const _kBrightness = 'brightness';
  static const _kFrozenPath = 'frozenPath';
  static const _kTurns = 'quarterTurns';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable(); // screen never sleeps while magnifying
    _boot();
  }

  Future<void> _boot() async {
    await _restore();
    await _initCamera();
  }

  // ---------- persistence ----------

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    _zoom = p.getDouble(_kZoom) ?? 1.0;
    _torch = p.getBool(_kTorch) ?? false;
    _brightness = p.getDouble(_kBrightness) ?? 0.8;
    _quarterTurns = p.getInt(_kTurns) ?? 0;

    final path = p.getString(_kFrozenPath);
    if (path != null && File(path).existsSync()) {
      _frozen = File(path);
    }

    await _applyBrightness(_brightness);
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kZoom, _zoom);
    await p.setBool(_kTorch, _torch);
    await p.setDouble(_kBrightness, _brightness);
    await p.setInt(_kTurns, _quarterTurns);
    if (_frozen != null) {
      await p.setString(_kFrozenPath, _frozen!.path);
    } else {
      await p.remove(_kFrozenPath);
    }
  }

  // ---------- camera ----------

  Future<void> _initCamera() async {
    try {
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final c = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await c.initialize();
      await c.setFocusMode(FocusMode.auto);

      _minZoom = await c.getMinZoomLevel();
      _maxZoom = await c.getMaxZoomLevel();
      _zoom = _zoom.clamp(_minZoom, _maxZoom);

      await c.setZoomLevel(_zoom);
      await c.setFlashMode(_torch ? FlashMode.torch : FlashMode.off);

      if (!mounted) return;
      setState(() {
        _controller = c;
        _ready = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _setZoom(double v) async {
    final z = v.clamp(_minZoom, _maxZoom);
    setState(() => _zoom = z);
    await _controller?.setZoomLevel(z);
  }

  Future<void> _toggleTorch() async {
    final next = !_torch;
    setState(() => _torch = next);
    await _controller?.setFlashMode(next ? FlashMode.torch : FlashMode.off);
    await _save();
  }

  Future<void> _applyBrightness(double v) async {
    try {
      await ScreenBrightness().setApplicationScreenBrightness(v);
    } catch (_) {
      // plugin unavailable on some ROMs — fail quietly
    }
  }

  // ---------- freeze frame ----------

  Future<void> _toggleFreeze() async {
    if (_frozen != null) {
      setState(() => _frozen = null);
      await _save();
      return;
    }

    final c = _controller;
    if (c == null || !c.value.isInitialized) return;

    try {
      final shot = await c.takePicture();
      final dir = await getApplicationDocumentsDirectory();
      final dest = File('${dir.path}/frozen.jpg');
      await File(shot.path).copy(dest.path);
      // bust Flutter's image cache so the new file actually shows
      imageCache.clear();
      imageCache.clearLiveImages();
      if (!mounted) return;
      setState(() => _frozen = dest);
      await _save();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Freeze failed: $e')));
    }
  }

  // ---------- view ----------

  Future<void> _rotate() async {
    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
    await _save();
  }

  void _setUiHidden(bool hidden) {
    setState(() => _uiHidden = hidden);
    // hide the status/nav bars too, so the picture gets the whole screen
    SystemChrome.setEnabledSystemUIMode(
      hidden ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  // ---------- lifecycle ----------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      _save();
      c.dispose();
      _controller = null;
      _ready = false;
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
      _applyBrightness(_brightness);
      if (_uiHidden) _setUiHidden(true); // Android can drop immersive mode
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _controller?.dispose();
    super.dispose();
  }

  // ---------- ui ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RotatedBox(quarterTurns: _quarterTurns, child: _viewport()),
            if (_uiHidden)
              Align(alignment: Alignment.topRight, child: _showUiButton())
            else
              Align(alignment: Alignment.bottomCenter, child: _controls()),
          ],
        ),
      ),
    );
  }

  Widget _viewport() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Camera error:\n$_error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }

    if (_frozen != null) {
      return InteractiveViewer(
        maxScale: 6,
        child: Image.file(_frozen!, fit: BoxFit.contain, gaplessPlayback: true),
      );
    }

    final c = _controller;
    if (!_ready || c == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        onScaleStart: (_) => _baseZoom = _zoom,
        onScaleUpdate: (d) {
          if (d.pointerCount < 2) return;
          _setZoom(_baseZoom * d.scale);
        },
        onScaleEnd: (_) => _save(),
        onTapUp: (d) async {
          // tap to refocus on that point
          await c.setFocusPoint(
            Offset(
              d.localPosition.dx / box.maxWidth,
              d.localPosition.dy / box.maxHeight,
            ),
          );
        },
        child: CameraPreview(c),
      ),
    );
  }

  Widget _controls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      color: const Color(0x8C000000), // black @ 55%
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _sliderRow(
            icon: Icons.search,
            label: '${_zoom.toStringAsFixed(1)}x',
            value: _zoom,
            min: _minZoom,
            max: _maxZoom,
            onChanged: _frozen == null ? _setZoom : null,
            onEnd: _save,
          ),
          _sliderRow(
            icon: Icons.brightness_6,
            label: '${(_brightness * 100).round()}%',
            value: _brightness,
            min: 0.05,
            max: 1.0,
            onChanged: (v) {
              setState(() => _brightness = v);
              _applyBrightness(v);
            },
            onEnd: _save,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _bigButton(
                icon: _torch ? Icons.flashlight_on : Icons.flashlight_off,
                label: 'Light',
                active: _torch,
                onTap: _toggleTorch,
              ),
              _bigButton(
                icon: _frozen == null ? Icons.pause : Icons.play_arrow,
                label: _frozen == null ? 'Freeze' : 'Live',
                active: _frozen != null,
                onTap: _toggleFreeze,
              ),
              _bigButton(
                icon: Icons.rotate_right,
                label: 'Rotate',
                active: _quarterTurns != 0,
                onTap: _rotate,
              ),
              _bigButton(
                icon: Icons.visibility_off,
                label: 'Hide',
                active: false,
                onTap: () => _setUiHidden(true),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required IconData icon,
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double>? onChanged,
    required VoidCallback onEnd,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
            onChangeEnd: (_) => onEnd(),
          ),
        ),
        SizedBox(width: 52, child: Text(label, textAlign: TextAlign.right)),
      ],
    );
  }

  Widget _bigButton({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: active
                ? Colors.amber.shade700
                : Colors.grey.shade800,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icon), const SizedBox(height: 2), Text(label)],
          ),
        ),
      ),
    );
  }

  // Shown in the corner while the controls are hidden; big enough to find
  // by feel, faint enough not to cover the picture.
  Widget _showUiButton() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: IconButton.filled(
        iconSize: 32,
        onPressed: () => _setUiHidden(false),
        icon: const Icon(Icons.visibility),
        tooltip: 'Show controls',
        style: IconButton.styleFrom(
          backgroundColor: const Color(0x66000000),
          foregroundColor: Colors.white70,
        ),
      ),
    );
  }
}
