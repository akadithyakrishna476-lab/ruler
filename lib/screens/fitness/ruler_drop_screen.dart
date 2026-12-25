import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/athlete_profile_models.dart';
import '../../services/fitness_service.dart';
import '../../theme/app_colors.dart';
import 'fitness_knowledge_data.dart';

class RulerDropScreen extends StatefulWidget {
  const RulerDropScreen({
    super.key,
    required this.uid,
    required this.spec,
    this.fitnessService,
  });

  final String uid;
  final FitnessTestSpec spec;
  final FitnessService? fitnessService;

  @override
  State<RulerDropScreen> createState() => _RulerDropScreenState();
}

class _RulerDropTrial {
  const _RulerDropTrial(this.measurementCm);

  final double measurementCm;
}

class _RulerDropScreenState extends State<RulerDropScreen> {
  late final FitnessService _service =
      widget.fitnessService ?? FitnessService();
  final List<_RulerDropTrial> _trials = [];
  double? _initialReferenceCm;
  bool _testStarted = false;
  bool _scaleConfirmed = false;
  bool _cameraOpen = false;
  bool _isAnalyzing = false;
  String _rulerLengthText = '30';
  late final TextEditingController _rulerLengthController =
      TextEditingController(text: '30');
  CameraController? _cameraController;
  bool _rulerDetected = false;
  bool _handDetected = false;
  bool _isOpeningCamera = false;
  bool _streamInFlight = false;
  DateTime? _lastPoseFrame;
  Timer? _automaticPositionTimer;
  String _detectionStatus = 'Looking for ruler...';
  bool _isSaving = false;
  String? _error;

  double get _averageDistance {
    if (_trials.isEmpty) return 0;
    return _trials.map((trial) => trial.measurementCm).reduce((a, b) => a + b) /
        _trials.length;
  }

  @override
  void initState() {
    super.initState();
    // Camera initialization begins after the existing scale confirmation step,
    // which supplies the required ruler calibration.
  }

  Future<void> _saveResult() async {
    if (_trials.length != 3) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await _service.saveAssessment(
        FitnessAssessmentRecord(
          uid: widget.uid,
          category: widget.spec.category,
          testName: widget.spec.name,
          resultValue: _averageDistance,
          unit: 'cm',
          calibrationUsed: true,
          secondaryMetrics: {
            'trials_cm':
                _trials.map((trial) => trial.measurementCm).toList(),
            'average_measurement_cm': _averageDistance,
          },
          assessmentSource: 'Three Trial Ruler Reading',
          status: 'completed',
        ),
      );
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ruler Drop result saved.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Unable to save result. Please try again.';
      });
    }
  }

  void _reset() {
    _cameraController?.dispose();
    _cameraController = null;
    setState(() {
      _trials.clear();
      _testStarted = false;
      _scaleConfirmed = false;
      _cameraOpen = false;
      _error = null;
    });
  }

  @override
  void dispose() {
    _automaticPositionTimer?.cancel();
    _cameraController?.dispose();
    _rulerLengthController.dispose();
    super.dispose();
  }

  Future<void> _openCamera() async {
    if (_isOpeningCamera || _cameraController != null) return;
    final rulerLength = double.tryParse(_rulerLengthText.trim());
    if (rulerLength == null || rulerLength <= 0 || rulerLength > 100) {
      setState(() => _error = 'Enter a valid actual ruler length in centimetres.');
      return;
    }
    setState(() {
      _isOpeningCamera = true;
      _error = null;
    });
    PermissionStatus permission;
    try {
      permission = await Permission.camera.request();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isOpeningCamera = false;
        _error = 'Camera permission could not be requested. Please retry.';
      });
      return;
    }
    if (!permission.isGranted) {
      if (!mounted) return;
      setState(() {
        _isOpeningCamera = false;
        _error = 'Camera permission is required for this test.';
      });
      return;
    }
    List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isOpeningCamera = false;
        _error = 'Camera could not be initialized. Please retry.';
      });
      return;
    }
    if (!mounted) return;
    if (cameras.isEmpty) {
      setState(() {
        _isOpeningCamera = false;
        _error = 'No camera was detected on this device.';
      });
      return;
    }
    final rearCamera = cameras.cast<CameraDescription?>().firstWhere(
      (camera) => camera?.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    )!;
    final controller = CameraController(
      rearCamera,
      ResolutionPreset.veryHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    try {
      await controller.initialize();
      try {
        await controller.setFocusMode(FocusMode.auto);
        await controller.setExposureMode(ExposureMode.auto);
      } catch (_) {
        // Some Android camera implementations only support platform defaults.
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _isOpeningCamera = false;
        _cameraController = controller;
        _cameraOpen = true;
        _scaleConfirmed = true;
        _error = null;
        _detectionStatus = 'Looking for ruler...';
      });
      unawaited(_startPositionStream(controller));
      unawaited(_refreshAutomaticPosition());
      _automaticPositionTimer?.cancel();
      _automaticPositionTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) {
          if (mounted &&
              !_isAnalyzing &&
              _cameraController != null &&
              _cameraController!.value.isInitialized) {
            unawaited(_refreshAutomaticPosition());
          }
        },
      );
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _isOpeningCamera = false;
        _error = 'Unable to start the camera. Please retry.';
      });
    }
  }

  Future<void> _startPositionStream(CameraController controller) async {
    if (kIsWeb ||
        !controller.value.isInitialized ||
        controller.value.isStreamingImages ||
        controller.value.isRecordingVideo) {
      return;
    }
    try {
      await controller.startImageStream(_onPositionFrame);
    } catch (_) {}
  }

  Future<void> ensurePositionStream(CameraController controller) async {
    if (!controller.value.isInitialized ||
        controller.value.isRecordingVideo) {
      return;
    }
    if (!controller.value.isStreamingImages) {
      await _startPositionStream(controller);
    }
  }

  void _onPositionFrame(CameraImage image) {
    if (!mounted ||
        _streamInFlight ||
        _isAnalyzing ||
        _lastPoseFrame != null &&
            DateTime.now().difference(_lastPoseFrame!) <
                const Duration(milliseconds: 500)) {
      return;
    }
    if (!_service.supportsOnDevicePose ||
        image.format.group != ImageFormatGroup.yuv420 ||
        image.planes.length < 3) {
      return;
    }
    _lastPoseFrame = DateTime.now();
    _streamInFlight = true;
    unawaited(_processPositionPose(image));
  }

  Future<void> _processPositionPose(CameraImage image) async {
    try {
      final y = image.planes[0];
      final u = image.planes[1];
      final v = image.planes[2];
      final controller = _cameraController;
      if (controller == null) return;
      final result = await _service.detectPoseAndroidFrame(
        y: Uint8List.fromList(y.bytes),
        u: Uint8List.fromList(u.bytes),
        v: Uint8List.fromList(v.bytes),
        width: image.width,
        height: image.height,
        yRowStride: y.bytesPerRow,
        uvRowStride: u.bytesPerRow,
        uvPixelStride: u.bytesPerPixel ?? 1,
        rotationDegrees: controller.description.sensorOrientation,
      );
      if (!mounted) return;
      final landmarks = result?['landmarks'];
      var wristsVisible = false;
      if (landmarks is Map) {
        for (final side in const ['left', 'right']) {
          final thumb = landmarks['${side}_thumb'];
          final index = landmarks['${side}_index'];
          if (thumb is Map &&
              index is Map &&
              (thumb['visibility'] as num?) != null &&
              (index['visibility'] as num?) != null &&
              (thumb['visibility'] as num).toDouble() >= 0.25 &&
              (index['visibility'] as num).toDouble() >= 0.25) {
            wristsVisible = true;
            break;
          }
        }
      }
      if (wristsVisible != _handDetected) {
        setState(() {
          _handDetected = wristsVisible;
          _updateDetectionStatus();
        });
      }
    } catch (_) {
      // Keep the test gated; transient pose failures are shown in status.
    } finally {
      _streamInFlight = false;
    }
  }

  void _updateDetectionStatus() {
    if (_rulerDetected && _handDetected) {
      _detectionStatus = 'Ready to start.';
    } else if (_rulerDetected) {
      _detectionStatus = 'Ruler detected. Detecting hand...';
    } else if (_handDetected) {
      _detectionStatus = 'Hand detected. Looking for ruler...';
    } else {
      _detectionStatus = 'Looking for ruler...';
    }
  }

  Future<void> _refreshAutomaticPosition() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    setState(() => _detectionStatus = 'Detecting ruler...');
    var rulerDetected = false;
    var handDetected = false;
    var lastStatus = 'Ruler not detected.';
    try {
      for (var i = 0; i < 3; i++) {
        XFile file;
        try {
          file = await controller.takePicture();
        } catch (_) {
          if (controller.value.isStreamingImages) {
            try {
              await controller.stopImageStream().timeout(
                const Duration(seconds: 2),
              );
            } catch (_) {}
          }
          file = await controller.takePicture();
        }
        final imageBytes = await file.readAsBytes();
        try {
          final result = await _service.analyzeRulerDropFrame(
            imageBytes: imageBytes,
            fileName: file.name,
            rulerLengthCm: double.parse(_rulerLengthText.trim()),
          );
          rulerDetected = rulerDetected || result['detected'] == true;
          if (result['detected'] == true) {
            final pose = await _service.detectPoseAndroidJpeg(imageBytes);
            final landmarks = pose?['landmarks'];
            final rulerY1 = (result['ruler_y1'] as num?)?.toDouble();
            final rulerY2 = (result['ruler_y2'] as num?)?.toDouble();
            final rulerLength =
                (result['ruler_length_cm'] as num?)?.toDouble() ??
                double.parse(_rulerLengthText.trim());
            final frameHeight =
                (result['frame_height'] as num?)?.toDouble();
            Map<String, dynamic>? pinch;
            if (landmarks is Map) {
              for (final side in const ['left', 'right']) {
                final thumb = landmarks['${side}_thumb'];
                final index = landmarks['${side}_index'];
                if (thumb is Map && index is Map) {
                  pinch = {
                    'x': (((thumb['x'] as num?)?.toDouble() ?? 0) +
                            ((index['x'] as num?)?.toDouble() ?? 0)) /
                        2,
                    'y': (((thumb['y'] as num?)?.toDouble() ?? 0) +
                            ((index['y'] as num?)?.toDouble() ?? 0)) /
                        2,
                  };
                  break;
                }
              }
            }
            if (rulerY1 != null &&
                rulerY2 != null &&
                pinch != null &&
                (pinch['y'] as num?) != null &&
                rulerY2 != rulerY1) {
              final pinchY = (pinch['y'] as num).toDouble();
              final normalizedPinchY =
                  (pinchY * 1000.0).clamp(0.0, 1000.0) / 1000.0;
              final rulerX1 =
                  (result['ruler_x1'] as num?)?.toDouble();
              final rulerX2 =
                  (result['ruler_x2'] as num?)?.toDouble();
              final frameWidth =
                  (result['frame_width'] as num?)?.toDouble();
              if (rulerX1 != null &&
                  rulerX2 != null &&
                  frameHeight != null &&
                  frameWidth != null) {
                final ax = rulerX1 / frameWidth;
                final ay = rulerY1 / frameHeight;
                final bx = rulerX2 / frameWidth;
                final by = rulerY2 / frameHeight;
                final px = (pinch['x'] as num).toDouble();
                final py = normalizedPinchY;
                final vx = bx - ax;
                final vy = by - ay;
                final lenSq = vx * vx + vy * vy;
                if (lenSq > 0) {
                  var t =
                      ((px - ax) * vx + (py - ay) * vy) / lenSq;
                  t = t.clamp(0.0, 1.0);
                  _initialReferenceCm = t * rulerLength;
                }
              }
            }
          }
        } catch (error) {
          lastStatus = error.toString();
        }

        try {
          final pose = await _service.detectPoseAndroidJpeg(imageBytes);
          final landmarks = pose?['landmarks'];
          if (landmarks is Map) {
            for (final side in const ['left', 'right']) {
              final thumb = landmarks['${side}_thumb'];
              final index = landmarks['${side}_index'];
              if (thumb is Map &&
                  index is Map &&
                  (thumb['visibility'] as num?) != null &&
                  (index['visibility'] as num?) != null &&
                  (thumb['visibility'] as num).toDouble() >= 0.25 &&
                  (index['visibility'] as num).toDouble() >= 0.25) {
                handDetected = true;
                break;
              }
            }
          }
        } catch (_) {}
        if (rulerDetected && handDetected) break;
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
    } catch (error) {
      lastStatus = error.toString();
    }
    if (!mounted) return;
    setState(() {
      _rulerDetected = rulerDetected;
      _handDetected = handDetected;
      if (!rulerDetected) {
        _detectionStatus = lastStatus.contains('blurry')
            ? 'Image blurry. Adjust camera focus.'
            : lastStatus.contains('lighting')
            ? 'Improve lighting or reposition the ruler.'
            : lastStatus.contains('ruler') ||
                  lastStatus.contains('Ruler')
            ? 'Ruler not detected. Adjust camera position.'
            : 'Detection failed. Adjust camera position and retry.';
      } else if (!handDetected) {
        _detectionStatus =
            'Ruler detected. Hand not detected. Position thumb and index finger in view.';
      } else if (_initialReferenceCm == null) {
        _detectionStatus =
            'Ruler detected, but the initial pinch position could not be calibrated.';
      } else {
        _detectionStatus =
            'Ruler detected. Hand detected. Initial measurement ${_initialReferenceCm!.toStringAsFixed(1)} cm. Position verified.';
      }
    });
    if (mounted) {
      unawaited(_startPositionStream(controller));
    }
  }

  Future<void> _startExperiment() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    setState(() {
      _isAnalyzing = true;
      _error = null;
      _detectionStatus = 'Capturing ruler measurement...';
    });
    if (controller.value.isStreamingImages) {
      await controller.stopImageStream().timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
    }
    try {
      final rulerLength = double.parse(_rulerLengthText.trim());
      for (var attempt = 0; attempt < 3; attempt++) {
        final file = await controller.takePicture();
        final bytes = await file.readAsBytes();
        debugPrint(
          'RulerDrop: camera image received bytes=${bytes.length} attempt=${attempt + 1}',
        );
        final frame = await _service.analyzeRulerDropFrame(
          imageBytes: bytes,
          fileName: file.name,
          rulerLengthCm: rulerLength,
        );
        debugPrint(
          'RulerDrop: frame analysis $frame',
        );
        if (frame['detected'] != true) {
          continue;
        }
        final scaleMarks =
            (frame['scale_mark_positions_px'] as List?)
                ?.map((value) => (value as num).toDouble())
                .toList() ??
            const <double>[];
        debugPrint(
          'RulerDrop: ruler orientation=${frame['vertical_angle_deviation_deg']} '
          'scale_marks=${scaleMarks.length} marks=$scaleMarks',
        );
        final pose = await _service.detectPoseAndroidJpeg(bytes);
        final landmarks = pose?['landmarks'];
        debugPrint('RulerDrop: pose landmarks=$landmarks');
        Map<String, dynamic>? pinch;
        if (landmarks is Map) {
          for (final side in const ['left', 'right']) {
            final thumb = landmarks['${side}_thumb'];
            final index = landmarks['${side}_index'];
            if (thumb is Map && index is Map) {
              pinch = {
                'x': (((thumb['x'] as num?)?.toDouble() ?? 0) +
                        ((index['x'] as num?)?.toDouble() ?? 0)) / 2,
                'y': (((thumb['y'] as num?)?.toDouble() ?? 0) +
                        ((index['y'] as num?)?.toDouble() ?? 0)) / 2,
              };
              debugPrint(
                'RulerDrop: thumb=$thumb index=$index pinch=$pinch',
              );
              break;
            }
          }
        }
        final rulerY1 = (frame['ruler_y1'] as num?)?.toDouble();
        final rulerY2 = (frame['ruler_y2'] as num?)?.toDouble();
        final frameHeight = (frame['frame_height'] as num?)?.toDouble();
        if (pinch == null ||
            rulerY1 == null ||
            rulerY2 == null ||
            frameHeight == null) {
          continue;
        }
        final rulerX1 = (frame['ruler_x1'] as num?)?.toDouble();
        final rulerX2 = (frame['ruler_x2'] as num?)?.toDouble();
        final frameWidth = (frame['frame_width'] as num?)?.toDouble();
        if (rulerX1 == null ||
            rulerX2 == null ||
            frameWidth == null) {
          continue;
        }
        final ax = rulerX1 / frameWidth;
        final ay = rulerY1 / frameHeight;
        final bx = rulerX2 / frameWidth;
        final by = rulerY2 / frameHeight;
        final px = (pinch['x'] as num).toDouble();
        final py = (pinch['y'] as num).toDouble();
        final vx = bx - ax;
        final vy = by - ay;
        final lenSq = vx * vx + vy * vy;
        if (lenSq <= 0) continue;
        var t = ((px - ax) * vx + (py - ay) * vy) / lenSq;
        if (t < -0.08 || t > 1.08) {
          debugPrint('RulerDrop: pinch outside ruler axis t=$t');
          continue;
        }
        t = t.clamp(0.0, 1.0);
        final measuredCm = (t * rulerLength).clamp(0.0, rulerLength);
        debugPrint(
          'RulerDrop: calculated measurement=${measuredCm.toStringAsFixed(2)} cm',
        );
        final trial = _RulerDropTrial(measuredCm);
        if (!mounted) return;
        setState(() {
          _trials.add(trial);
          _isAnalyzing = false;
          _error = null;
          _detectionStatus =
              'Measurement successful: ${measuredCm.toStringAsFixed(1)} cm.';
        });
        await _saveTrial(trial);
        unawaited(_startPositionStream(controller));
        return;
      }
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _error =
            'Ruler or thumb/index pinch could not be detected clearly. Reposition and retry.';
        _detectionStatus = 'Detection failed.';
      });
      unawaited(_startPositionStream(controller));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _error =
            'The captured image could not be analyzed. Reposition and retry.';
      });
      unawaited(_startPositionStream(controller));
    }
  }

  Future<void> _saveTrial(_RulerDropTrial trial) async {
    if (_trials.length > 3) return;
    try {
      await _service.saveAssessment(
        FitnessAssessmentRecord(
          uid: widget.uid,
          category: widget.spec.category,
          testName: widget.spec.name,
          resultValue: trial.measurementCm,
          unit: 'cm',
          calibrationUsed: true,
          secondaryMetrics: {
            'trial': _trials.length,
            'measurement_cm': trial.measurementCm,
          },
          assessmentSource: 'Ruler Reading Trial',
          status: 'completed',
        ),
      );
    } catch (error) {
      debugPrint('Unable to save ruler reading trial: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete = _trials.length == 3;
    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.darkNavy,
        foregroundColor: AppColors.white,
        title: const Text('Ruler Drop Test'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.darkNavy, AppColors.navySurface],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!_testStarted) ...[
              _sectionCard(
                title: 'Test Procedure',
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Instruction('1', 'A partner holds a ruler vertically.'),
                    _Instruction(
                      '2',
                      'Hold your forearm and hand steady. Place the thumb and index finger on opposite sides of the ruler at the 0 cm starting position, without touching or pinching the ruler.',
                    ),
                    _Instruction(
                      '3',
                      'The ruler is held vertically with the 0 cm end level with the top of the open thumb-and-index-finger gap.',
                    ),
                    _Instruction(
                      '4',
                      'The partner releases the ruler unexpectedly, without giving a countdown or other immediate visual/verbal warning.',
                    ),
                    _Instruction(
                      '5',
                      'Catch the ruler as quickly as possible with the thumb and index finger.',
                    ),
                    _Instruction(
                      '6',
                      'Keep the ruler and catching point visible. The camera detects and records the ruler catch automatically.',
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Complete 3 trials. The average distance is converted using: t = sqrt(2 × (distance in metres) / 9.81).',
                      style: TextStyle(
                        color: AppColors.mutedWhite,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => setState(() => _testStarted = true),
                child: const Text('Start Test'),
              ),
            ] else if (!_scaleConfirmed) ...[
              _sectionCard(
                title: 'Ruler Scale Measurement',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enter the actual length of the ruler you will use. Position the ruler vertically so its full length and markings are visible beside the participant’s thumb and index finger.',
                      style: TextStyle(
                        color: AppColors.mutedWhite,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (value) => _rulerLengthText = value,
                      controller: _rulerLengthController,
                      decoration: const InputDecoration(
                        labelText: 'Actual ruler length (cm)',
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _openCamera,
                      child: const Text('Confirm Scale & Open Camera'),
                    ),
                  ],
                ),
              ),
            ] else if (_cameraOpen) ...[
              if (!complete) ...[
                _sectionCard(
                  title: 'Trial ${_trials.length + 1} of 3',
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Partner: hold the ruler vertically and release it unpredictably, without a countdown or immediate visual/verbal warning.',
                        style: TextStyle(
                          color: AppColors.white,
                          height: 1.4,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Athlete: keep your thumb and index finger open at zero, catch with a pinch, then keep the ruler still.',
                        style: TextStyle(
                          color: AppColors.mutedWhite,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_cameraController != null &&
                    _cameraController!.value.isInitialized)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final previewSize =
                          _cameraController!.value.previewSize;
                      var previewAspect =
                          _cameraController!.value.aspectRatio;
                      if (previewSize != null) {
                        final sensorOrientation =
                            _cameraController!.description.sensorOrientation;
                        previewAspect = sensorOrientation % 180 == 0
                            ? previewSize.width / previewSize.height
                            : previewSize.height / previewSize.width;
                      }
                      return AspectRatio(
                        aspectRatio: previewAspect,
                        child: CameraPreview(_cameraController!),
                      );
                    },
                  ),
                const SizedBox(height: 12),
                Text(
                  _detectionStatus,
                  style: TextStyle(
                    color: _rulerDetected && _handDetected
                        ? Colors.greenAccent
                        : AppColors.electricBlueBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Keep the complete ruler, readable markings, thumb, index finger, and catch area visible. Keep the camera steady and the ruler close enough for its markings to be readable.',
                  style: TextStyle(color: AppColors.mutedWhite),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                    onPressed: _cameraController == null ||
                            !_cameraController!.value.isInitialized ||
                            _isAnalyzing ||
                            _trials.length >= 3
                      ? null
                      : _startExperiment,
                  child: const Text('Start Experiment'),
                ),
              ],
              if (_trials.isNotEmpty) ...[
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Trials',
                  child: Column(
                    children: [
                      for (var i = 0; i < _trials.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Trial ${i + 1}: ${_trials[i].measurementCm.toStringAsFixed(1)} cm',
                            style: const TextStyle(color: AppColors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (complete) ...[
                const SizedBox(height: 16),
                _sectionCard(
                  title: 'Results',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < _trials.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Trial ${i + 1}: ${_trials[i].measurementCm.toStringAsFixed(1)} cm',
                            style: const TextStyle(
                              color: AppColors.white,
                              height: 1.3,
                            ),
                          ),
                        ),
                      const Divider(),
                      Text(
                        'Average measurement: ${_averageDistance.toStringAsFixed(1)} cm',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveResult,
                  child: Text(_isSaving ? 'Saving...' : 'Save Result'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _reset,
                  child: const Text('Retake Test'),
                ),
              ],
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.errorRed),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardNavy,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Instruction extends StatelessWidget {
  const _Instruction(this.number, this.text);

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              number,
              style: const TextStyle(
                color: AppColors.electricBlueBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.white,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
