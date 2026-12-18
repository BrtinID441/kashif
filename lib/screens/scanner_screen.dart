import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final _nameController = TextEditingController();
  CameraController? _cameraController;
  String? _cameraError;
  File? _photo;
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _initCamera(CameraLensDirection.front);
  }

  Future<void> _initCamera(CameraLensDirection direction) async {
    await _cameraController?.dispose();
    try {
      final cameras = await availableCameras();
      CameraDescription? selected;
      for (final camera in cameras) {
        if (camera.lensDirection == direction) {
          selected = camera;
          break;
        }
      }
      selected ??= cameras.isNotEmpty ? cameras.first : null;
      if (selected == null) throw Exception('لا توجد كاميرا متاحة');
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _cameraError = error.toString());
    }
  }

  Future<void> _takePhoto() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (_nameController.text.trim().isEmpty) {
      _showError('يرجى إدخال الاسم أولاً');
      return;
    }
    final picture = await controller.takePicture();
    setState(() => _photo = File(picture.path));
    await _showMessage();
  }

  Future<void> _switchCamera() async {
    final controller = _cameraController;
    if (controller == null) return;
    final current = controller.description.lensDirection;
    await _initCamera(
      current == CameraLensDirection.front
          ? CameraLensDirection.back
          : CameraLensDirection.front,
    );
  }

  Future<void> _showMessage() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showError('يرجى إدخال الاسم');
      return;
    }

    setState(() => _isAnalyzing = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _isAnalyzing = false);

    final box = Hive.box('peopleBox');
    List<String>? messages;
    for (final value in box.values) {
      if (value is Map &&
          value['name']?.toString().trim().toLowerCase() ==
              name.toLowerCase()) {
        messages = List<String>.from(value['messages'] ?? []);
        break;
      }
    }

    if (messages == null || messages.isEmpty) {
      _showError('لا توجد رسائل لهذا الاسم');
      return;
    }
    final message = messages[Random().nextInt(messages.length)];
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'إغلاق',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => _MessageSheet(message: message),
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'الاسم',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 420,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_photo != null)
                    Image.file(_photo!, fit: BoxFit.cover)
                  else if (controller != null && controller.value.isInitialized)
                    CameraPreview(controller)
                  else
                    Center(
                      child: Text(_cameraError ?? 'جاري تشغيل الكاميرا...'),
                    ),
                  if (_cameraError == null)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: FilledButton.icon(
                        onPressed: _switchCamera,
                        icon: const Icon(Icons.cameraswitch),
                        label: const Text('تبديل الكاميرا'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _isAnalyzing ? null : _takePhoto,
            icon: const Icon(Icons.camera_alt),
            label: Text(_photo == null ? 'تصوير' : 'إعادة التصوير'),
          ),
          const SizedBox(height: 8),
        ],
      );
  }
}

class _MessageSheet extends StatelessWidget {
  const _MessageSheet({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6D28D9).withValues(alpha: 0.28),
                    blurRadius: 40,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF6D28D9), Color(0xFFC084FC)],
                      ),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'الرسالة',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 25,
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: const Color(0xFF6D28D9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'إغلاق',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
