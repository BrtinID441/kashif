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
    final picture = await controller.takePicture();
    setState(() => _photo = File(picture.path));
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
    if (_photo == null) {
      _showError('يرجى أخذ صورة');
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
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('مرحباً $name'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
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
          FilledButton.tonalIcon(
            onPressed: _isAnalyzing ? null : _showMessage,
            icon: _isAnalyzing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(_isAnalyzing ? 'جاري التحليل...' : 'عرض الرسالة'),
          ),
        ],
      );
  }
}
