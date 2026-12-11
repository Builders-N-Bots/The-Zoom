import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

late List<CameraDescription> cameras;

// Sharpens the JPEG at [src] into [dst]. Runs in a background isolate: a
// full-size photo takes a second or two, which would freeze the UI otherwise.
Future<void> writeSharpened(String src, String dst) async {
  final decoded = img.decodeJpg(await File(src).readAsBytes());
  if (decoded == null) throw const FormatException('could not read photo');
  // apply the EXIF rotation to the pixels, since the re-encoded file has none
  final upright = img.bakeOrientation(decoded);
  final sharp = img.convolution(
    upright,
    filter: const [0, -1, 0, -1, 5, -1, 0, -1, 0],
    amount: 0.8,
  );
  await File(dst).writeAsBytes(img.encodeJpg(sharp, quality: 92));
}

// Boosts contrast by [c] around mid-grey; makes pencil lines stand out.
ColorFilter contrastFilter(double c) {
  final t = (1 - c) * 128;
  return ColorFilter.matrix([
    c, 0, 0, 0, t, //
    0, c, 0, 0, t, //
    0, 0, c, 0, t, //
    0, 0, 0, 1, 0, //
  ]);
}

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
      title: 'The Zoom',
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
  bool _detail = false; // contrast boost live + sharpened still

  // Runtime-only
  double _minZoom = 1.0;
  double _maxZoom = 4.0;
  double _baseZoom = 1.0;
  bool _ready = false;
  bool _uiHidden = false;

  // Sharpened copy of the current freeze frame (built when Detail is on).
  File? _sharp;
  bool _sharpening = false;
  int _freezeId = 0; // bumps on every freeze so stale sharpen results drop

  // Focus: where the last tap/long-press landed (in preview pixels), whether
  // focus + exposure are locked there, and a timer that fades the ring.
  Offset? _focusSpot;
  bool _focusLocked = false;
  Timer? _focusRingTimer;
  String? _error;

  static const _kZoom = 'zoom';
  static const _kTorch = 'torch';
  static const _kBrightness = 'brightness';
  static const _kFrozenPath = 'frozenPath';
  static const _kTurns = 'quarterTurns';
  static const _kDetail = 'detail';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable(); // screen never sleeps while magnifying
    _boot();
  }

  Future<void> _boot() async {
    await _restore();
    _ensureSharp();
    await _initCamera();
  }

  // ---------- persistence ----------

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    _zoom = p.getDouble(_kZoom) ?? 1.0;
    _torch = p.getBool(_kTorch) ?? false;
    _brightness = p.getDouble(_kBrightness) ?? 0.8;
    _quarterTurns = p.getInt(_kTurns) ?? 0;
    _detail = p.getBool(_kDetail) ?? false;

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
    await p.setBool(_kDetail, _detail);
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
        // a fresh controller starts in auto focus, so any lock is gone
        _focusLocked = false;
        _focusSpot = null;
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
      setState(() {
        _frozen = null;
        _sharp = null;
        _freezeId++;
      });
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
      // The camera plugin writes each capture to the app cache and never
      // deletes it; remove it so only frozen.jpg is kept (PRIVACY.md).
      try {
        await File(shot.path).delete();
      } on FileSystemException catch (e) {
        debugPrint('Could not delete temp capture ${shot.path}: $e');
      }
      // bust Flutter's image cache so the new file actually shows
      imageCache.clear();
      imageCache.clearLiveImages();
      if (!mounted) return;
      setState(() {
        _frozen = dest;
        _sharp = null;
        _freezeId++;
      });
      _ensureSharp();
      await _save();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Freeze failed: $e')));
    }
  }

  // ---------- focus ----------

  // Point focus and metering at [spot] (normalised 0-1 within the preview).
  Future<void> _meterAt(CameraController c, Offset spot) async {
    if (c.value.focusPointSupported) await c.setFocusPoint(spot);
    if (c.value.exposurePointSupported) await c.setExposurePoint(spot);
  }

  // Tap: focus on that spot, like tapping in the stock camera. If focus was
  // locked, a tap releases the lock first.
  Future<void> _tapFocus(CameraController c, Offset local, Size box) async {
    _showFocusRing(local, locked: false);
    try {
      if (_focusLocked) {
        await c.setFocusMode(FocusMode.auto);
        await c.setExposureMode(ExposureMode.auto);
      }
      await _meterAt(c, _normalise(local, box));
    } catch (_) {
      // some devices reject metering points; plain autofocus still runs
    }
  }

  // Long-press: focus on that spot, let it settle, then hold it there (AF/AE
  // lock) so the picture stays sharp while the phone or page moves slightly.
  Future<void> _lockFocus(CameraController c, Offset local, Size box) async {
    HapticFeedback.mediumImpact();
    _showFocusRing(local, locked: true);
    try {
      await c.setFocusMode(FocusMode.auto);
      await c.setExposureMode(ExposureMode.auto);
      await _meterAt(c, _normalise(local, box));
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted || !_focusLocked) return; // tapped away meanwhile
      await c.setFocusMode(FocusMode.locked);
      await c.setExposureMode(ExposureMode.locked);
    } catch (e) {
      if (!mounted) return;
      setState(() => _focusLocked = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Focus lock failed: $e')));
    }
  }

  Future<void> _unlockFocus() async {
    final c = _controller;
    _focusRingTimer?.cancel();
    setState(() {
      _focusLocked = false;
      _focusSpot = null;
    });
    if (c == null) return;
    try {
      await c.setFocusMode(FocusMode.auto);
      await c.setExposureMode(ExposureMode.auto);
    } catch (_) {}
  }

  Offset _normalise(Offset local, Size box) => Offset(
        (local.dx / box.width).clamp(0.0, 1.0),
        (local.dy / box.height).clamp(0.0, 1.0),
      );

  void _showFocusRing(Offset local, {required bool locked}) {
    _focusRingTimer?.cancel();
    setState(() {
      _focusSpot = local;
      _focusLocked = locked;
    });
    // an unlocked ring fades out; a locked one stays to show where it's held
    if (!locked) {
      _focusRingTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted && !_focusLocked) setState(() => _focusSpot = null);
      });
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

  // ---------- detail / save ----------

  Future<void> _toggleDetail() async {
    setState(() => _detail = !_detail);
    _ensureSharp();
    await _save();
  }

  // Builds the sharpened copy of the freeze frame if Detail wants one.
  Future<void> _ensureSharp() async {
    final frozen = _frozen;
    if (!_detail || frozen == null || _sharp != null || _sharpening) return;
    final id = _freezeId;
    setState(() => _sharpening = true);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final src = frozen.path;
      final dst = '${dir.path}/frozen_sharp.jpg';
      await Isolate.run(() => writeSharpened(src, dst));
      imageCache.clear();
      imageCache.clearLiveImages();
      if (!mounted || id != _freezeId) return;
      setState(() => _sharp = File(dst));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Sharpen failed: $e')));
    } finally {
      if (mounted) setState(() => _sharpening = false);
      // a new freeze may have landed while this one was sharpening
      if (mounted && id != _freezeId) _ensureSharp();
    }
  }

  // Saves the freeze frame (sharpened, if Detail is on) to the Gallery.
  Future<void> _saveToGallery() async {
    final file = (_detail && _sharp != null) ? _sharp : _frozen;
    if (file == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await Gal.hasAccess(toAlbum: true) &&
          !await Gal.requestAccess(toAlbum: true)) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Save needs storage permission (Settings > Apps > The Zoom).')));
        return;
      }
      await Gal.putImage(file.path, album: 'Magnifier');
      HapticFeedback.lightImpact();
      messenger.showSnackBar(
          const SnackBar(content: Text('Saved to Gallery (Magnifier album)')));
    } on GalException catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('Save failed: ${e.type.message}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Save failed: $e')));
    }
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
    _focusRingTimer?.cancel();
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
      final shown = (_detail && _sharp != null) ? _sharp! : _frozen!;
      return Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            maxScale: 6,
            child: _detailed(
              Image.file(shown, fit: BoxFit.contain, gaplessPlayback: true),
            ),
          ),
          if (_sharpening) const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    final c = _controller;
    if (!_ready || c == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return GestureDetector(
          onScaleStart: (_) => _baseZoom = _zoom,
          onScaleUpdate: (d) {
            if (d.pointerCount < 2) return;
            _setZoom(_baseZoom * d.scale);
          },
          onScaleEnd: (_) => _save(),
          onTapUp: (d) => _tapFocus(c, d.localPosition, size),
          onLongPressStart: (d) => _lockFocus(c, d.localPosition, size),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _detailed(CameraPreview(c)),
              if (_focusSpot != null)
                Positioned(
                  left: _focusSpot!.dx - _kRing / 2,
                  top: _focusSpot!.dy - _kRing / 2,
                  child: IgnorePointer(child: _focusRing()),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailed(Widget child) => _detail
      ? ColorFiltered(colorFilter: contrastFilter(1.35), child: child)
      : child;

  static const double _kRing = 88;

  Widget _focusRing() {
    final color = _focusLocked ? Colors.amber : Colors.white;
    return Container(
      width: _kRing,
      height: _kRing,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: _focusLocked
          ? Align(
              alignment: Alignment.topCenter,
              child: Icon(Icons.lock, size: 18, color: color),
            )
          : null,
    );
  }

  // Shown above the controls while focus is locked; tapping it releases.
  Widget _lockBadge() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ActionChip(
        avatar: const Icon(Icons.lock, size: 18, color: Colors.black),
        label: const Text('Focus locked - tap to unlock',
            style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.amber,
        onPressed: _unlockFocus,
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
          if (_focusLocked && _frozen == null) _lockBadge(),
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
                icon: Icons.auto_fix_high,
                label: 'Detail',
                active: _detail,
                onTap: _toggleDetail,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _bigButton(
                icon: Icons.rotate_right,
                label: 'Rotate',
                active: _quarterTurns != 0,
                onTap: _rotate,
              ),
              _bigButton(
                icon: Icons.save_alt,
                label: 'Save',
                active: false,
                // only a freeze frame can be saved
                onTap: _frozen == null ? null : _saveToGallery,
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
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor:
                active ? Colors.amber.shade700 : Colors.grey.shade800,
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.grey.shade900,
            disabledForegroundColor: Colors.white38,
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
