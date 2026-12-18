import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../face_signature.dart';
import '../sface_embedding_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _nameController = TextEditingController();
  final _messageController = TextEditingController();
  final List<File> _images = [];
  final List<String> _faceSignatures = [];
  final List<String> _faceEmbeddings = [];
  bool _isGenerating = false;

  Future<void> _pickImage() async {
    final pickedFiles = await ImagePicker().pickMultiImage();
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _images
          ..clear()
          ..addAll(pickedFiles.map((file) => File(file.path)));
        _faceSignatures.clear();
        _faceEmbeddings.clear();
        _isGenerating = true;
      });
      final signatures = <String>[];
      final embeddings = <String>[];
      for (final imageFile in _images) {
        final signature = await _generateFaceSignature(imageFile);
        if (signature != null) signatures.add(signature);
        final embedding = await _generateFaceEmbedding(imageFile);
        if (embedding != null) embeddings.add(embedding);
      }
      if (mounted) {
        setState(() {
          _faceSignatures
            ..clear()
            ..addAll(signatures);
          _faceEmbeddings
            ..clear()
            ..addAll(embeddings);
          _isGenerating = false;
        });
      }
    }
  }

  Future<String?> _generateFaceSignature(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    final faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true,
        enableContours: true,
        enableLandmarks: true,
        enableTracking: true,
        minFaceSize: 0.15,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
    final faces = await faceDetector.processImage(inputImage);
    await faceDetector.close();
    if (faces.isEmpty) return null;
    if (faces.length > 1) return null;
    return jsonEncode(buildFaceSignature(faces.first));
  }

  Future<String?> _generateFaceEmbedding(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    final faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableContours: false,
        enableLandmarks: true,
        enableTracking: false,
        minFaceSize: 0.15,
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
    final faces = await faceDetector.processImage(inputImage);
    await faceDetector.close();
    if (faces.length != 1) return null;
    final embedding =
        await SFaceEmbeddingService.instance.embedding(imageFile, faces.first);
    return SFaceEmbeddingService.instance.encodeEmbedding(embedding);
  }

  void _saveData() {
    if (_nameController.text.isNotEmpty &&
        _images.isNotEmpty &&
        _faceSignatures.isNotEmpty) {
      final box = Hive.box('peopleBox');
      box.add({
        'name': _nameController.text,
        'imagePath': _images.first.path,
        'imagePaths': _images.map((image) => image.path).toList(),
        'messages': [_messageController.text],
        'faceSignature': _faceSignatures.first,
        'faceSignatures': _faceSignatures,
        'faceEmbedding':
            _faceEmbeddings.isNotEmpty ? _faceEmbeddings.first : null,
        'faceEmbeddings': _faceEmbeddings,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حفظ الشخص بنجاح ✅'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('الرجاء إدخال الاسم والصورة والرسالة والتأكد من ظهور وجه في الصورة'),
        backgroundColor: Color(0xFFEF4444),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إضافة شخص جديد'),
        elevation: 0,
        centerTitle: true,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.person_add_alt_rounded,
                size: 80,
                color: Color(0xFF6D28D9),
              ),
              const SizedBox(height: 24),
              const Text(
                'أضف شخص جديد',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'أدخل بيانات الشخص وحدد صورته للتوثيق',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF64748B),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              _buildTextField(
                controller: _nameController,
                label: 'الاسم الكامل',
                icon: Icons.person_rounded,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _messageController,
                label: 'الرسالة',
                icon: Icons.message_rounded,
              ),
              const SizedBox(height: 24),
              _buildImageSection(),
              const SizedBox(height: 24),
              if (_isGenerating) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6D28D9).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Column(
                    children: [
                      CircularProgressIndicator(
                        color: Color(0xFF6D28D9),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'جاري تحليل الوجه...',
                        style: TextStyle(
                          color: Color(0xFF6D28D9),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_faceSignatures.isNotEmpty && !_isGenerating) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF10B981),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'تم تحليل الوجه بنجاح ✅',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _saveData,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text(
                    'حفظ الشخص',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6D28D9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                    shadowColor: const Color(0xFF6D28D9).withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF64748B)),
          prefixIcon: Icon(icon, color: const Color(0xFF6D28D9)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildImageSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text(
          'صورة الشخص',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _isGenerating ? null : _pickImage,
          child: Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _images.isNotEmpty ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                width: 2,
                style: BorderStyle.solid,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: _images.isNotEmpty
                ? GridView.builder(
                    padding: const EdgeInsets.all(8),
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: _images.length,
                    itemBuilder: (_, index) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(_images[index], fit: BoxFit.cover),
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_rounded,
                        size: 48,
                        color: const Color(0xFF6D28D9).withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'انقر لاختيار عدة صور للشخص من المعرض',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
