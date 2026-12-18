import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:hive_flutter/hive_flutter.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    _cameras = await availableCameras();
    if (_cameras.isNotEmpty) {
      _controller = CameraController(_cameras[0], ResolutionPreset.medium);
      await _controller!.initialize();
      if (mounted) setState(() {});
    }
  }

  Future<void> _captureAndScan() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    setState(() => _isScanning = true);

    try {
      final XFile photo = await _controller!.takePicture();
      final File imageFile = File(photo.path);

      final inputImage = InputImage.fromFile(imageFile);
      final faceDetector = FaceDetector(options: FaceDetectorOptions(
        enableClassification: true,
        enableContours: true,
        enableLandmarks: true,
      ));
      final faces = await faceDetector.processImage(inputImage);
      await faceDetector.close();

      setState(() => _isScanning = false);

      if (faces.isEmpty) {
        _showDialog('لم يتم اكتشاف وجه', 'يرجى التقاط صورة واضحة للوجه');
        return;
      }

      final capturedSignature = _buildFaceSignature(faces.first);

      final box = Hive.box('peopleBox');
      String? bestMatchName;
      List<String> bestMatchMessages = [];
      double bestScore = 0.0;

      for (int i = 0; i < box.length; i++) {
        final person = box.getAt(i) as Map?;
        if (person == null) continue;
        final storedSig = person['faceSignature'] as String?;
        if (storedSig == null) continue;

        final score = _compareSignatures(capturedSignature, storedSig);
        if (score > bestScore && score > 0.5) {
          bestScore = score;
          bestMatchName = person['name'] as String?;
          bestMatchMessages = List<String>.from(person['messages'] ?? []);
        }
      }

      if (bestMatchName != null && bestMatchMessages.isNotEmpty) {
        _showResultDialog(bestMatchName, bestMatchMessages);
      } else {
        _showDialog('الشخص غير مسجل', 'لم يتم العثور على هذا الشخص في قاعدة البيانات');
      }
    } catch (e) {
      setState(() => _isScanning = false);
      _showDialog('خطأ', 'حدث خطأ أثناء المسح: $e');
    }
  }

  Map<String, double> _buildFaceSignature(Face face) {
    return {
      'bbWidth': face.boundingBox.width.toDouble(),
      'bbHeight': face.boundingBox.height.toDouble(),
      'bbLeft': face.boundingBox.left.toDouble(),
      'bbTop': face.boundingBox.top.toDouble(),
      'headZ': face.headEulerAngleZ ?? 0.0,
      'smile': face.smilingProbability ?? 0.0,
      'leftEye': face.leftEyeOpenProbability ?? 0.0,
      'rightEye': face.rightEyeOpenProbability ?? 0.0,
    };
  }

  double _compareSignatures(Map<String, double> a, String bJson) {
    try {
      final b = Map<String, double>.from(jsonDecode(bJson) as Map);
      double diff = 0;
      int count = 0;
      a.forEach((key, val) {
        if (b.containsKey(key)) {
          diff += (val - b[key]!).abs();
          count++;
        }
      });
      if (count == 0) return 0.0;
      final avgDiff = diff / count;
      return 1.0 / (1.0 + avgDiff * 2);
    } catch (e) {
      return 0.0;
    }
  }

  void _showDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E293B),
            fontSize: 20,
          ),
        ),
        content: Text(
          content,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 16,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'حسناً',
              style: TextStyle(
                color: Color(0xFF6D28D9),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showResultDialog(String name, List<String> messages) {
    final random = messages[
        DateTime.now().millisecond % messages.length];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.95),
        title: Text(
          'أهلاً بك $name',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 24,
          ),
        ),
        content: Text(
          random,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'إغلاق',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _controller == null || !_controller!.value.isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                // Camera preview with border
                Container(
                  width: double.infinity,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFF6D28D9),
                      width: 4,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CameraPreview(_controller!),
                  ),
                ),
                // Corner scanner effect
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: ScannerFramePainter(),
                    ),
                  ),
                ),
                // Scan overlay
                if (_isScanning)
                  Container(
                    color: Colors.black.withValues(alpha: 0.5),
                    child: const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            color: Color(0xFF6D28D9),
                          ),
                          SizedBox(height: 20),
                          Text(
                            'جاري المسح والتعرف على الوجه...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _isScanning ? null : _captureAndScan,
        backgroundColor: const Color(0xFF6D28D9),
        child: const Icon(
          Icons.camera_alt_rounded,
          color: Colors.white,
          size: 28,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class ScannerFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF6D28D9)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    final cornerLength = 40.0;
    final cornerThickness = 6.0;

    // Top-left
    canvas.drawLine(
      Offset(40, 40),
      Offset(40 + cornerLength, 40),
      paint..strokeWidth = cornerThickness,
    );
    canvas.drawLine(
      Offset(40, 40),
      Offset(40, 40 + cornerLength),
      paint..strokeWidth = cornerThickness,
    );

    // Top-right
    canvas.drawLine(
      Offset(size.width - 40, 40),
      Offset(size.width - 40 - cornerLength, 40),
      paint..strokeWidth = cornerThickness,
    );
    canvas.drawLine(
      Offset(size.width - 40, 40),
      Offset(size.width - 40, 40 + cornerLength),
      paint..strokeWidth = cornerThickness,
    );

    // Bottom-left
    canvas.drawLine(
      Offset(40, size.height - 40),
      Offset(40 + cornerLength, size.height - 40),
      paint..strokeWidth = cornerThickness,
    );
    canvas.drawLine(
      Offset(40, size.height - 40),
      Offset(40, size.height - 40 - cornerLength),
      paint..strokeWidth = cornerThickness,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(size.width - 40, size.height - 40),
      Offset(size.width - 40 - cornerLength, size.height - 40),
      paint..strokeWidth = cornerThickness,
    );
    canvas.drawLine(
      Offset(size.width - 40, size.height - 40),
      Offset(size.width - 40, size.height - 40 - cornerLength),
      paint..strokeWidth = cornerThickness,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
