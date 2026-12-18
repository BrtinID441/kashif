import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';

class SFaceEmbeddingService {
  SFaceEmbeddingService._();

  static final SFaceEmbeddingService instance = SFaceEmbeddingService._();

  OrtSession? _session;
  bool _initializing = false;

  Future<void> initialize() async {
    if (_session != null || _initializing) return;
    _initializing = true;
    try {
      OrtEnv.instance.init();
      final model = await rootBundle.load('assets/models/sface.onnx');
      _session = OrtSession.fromBuffer(
        model.buffer.asUint8List(),
        OrtSessionOptions(),
      );
    } finally {
      _initializing = false;
    }
  }

  Future<List<double>> embedding(File imageFile, Face face) async {
    await initialize();
    final session = _session;
    if (session == null) throw StateError('SFace session is unavailable');

    final bytes = await imageFile.readAsBytes();
    final source = img.decodeImage(bytes);
    if (source == null) throw StateError('Unable to decode image');

    final box = face.boundingBox;
    final marginX = box.width * 0.18;
    final marginY = box.height * 0.18;
    final x = max(0, (box.left - marginX).round());
    final y = max(0, (box.top - marginY).round());
    final right = min(source.width, (box.right + marginX).round());
    final bottom = min(source.height, (box.bottom + marginY).round());
    final cropWidth = max(1, right - x);
    final cropHeight = max(1, bottom - y);

    final crop = img.copyCrop(
      source,
      x: x,
      y: y,
      width: cropWidth,
      height: cropHeight,
    );
    final aligned = img.copyResize(
      crop,
      width: 112,
      height: 112,
      interpolation: img.Interpolation.linear,
    );

    final chw = Float32List(3 * 112 * 112);
    var offset = 0;
    for (var channel = 0; channel < 3; channel++) {
      for (var yPos = 0; yPos < 112; yPos++) {
        for (var xPos = 0; xPos < 112; xPos++) {
          final pixel = aligned.getPixel(xPos, yPos);
          final channelValue =
              channel == 0 ? pixel.r : (channel == 1 ? pixel.g : pixel.b);
          chw[offset++] = channelValue / 127.5 - 1;
        }
      }
    }

    final input = OrtValueTensor.createTensorWithDataList(
      [chw],
      [1, 3, 112, 112],
    );
    try {
      final outputs = await session.runAsync(
        OrtRunOptions(),
        {'data': input},
        ['fc1'],
      );
      if (outputs == null || outputs.isEmpty) {
        throw StateError('SFace produced no output');
      }
      final tensor = outputs.first;
      if (tensor is! OrtValueTensor) {
        throw StateError('Unexpected SFace output');
      }
      final result = _flatten(tensor.value);
      if (result.isEmpty) throw StateError('Empty SFace embedding');

      var norm = 0.0;
      for (final value in result) {
        norm += value * value;
      }
      norm = sqrt(norm);
      if (norm == 0) throw StateError('Invalid SFace embedding');
      return result.map((value) => value / norm).toList();
    } finally {
      input.release();
    }
  }

  List<double> _flatten(Object? value) {
    if (value is double) return [value];
    if (value is num) return [value.toDouble()];
    if (value is List) {
      final result = <double>[];
      for (final item in value) {
        result.addAll(_flatten(item));
      }
      return result;
    }
    if (value is Iterable) {
      final result = <double>[];
      for (final item in value) {
        result.addAll(_flatten(item));
      }
      return result;
    }
    return [];
  }

  double cosineSimilarity(List<double> first, List<double> second) {
    if (first.isEmpty || first.length != second.length) return -1;
    var dot = 0.0;
    for (var i = 0; i < first.length; i++) {
      dot += first[i] * second[i];
    }
    return dot;
  }

  String encodeEmbedding(List<double> embedding) => jsonEncode(embedding);

  List<double> decodeEmbedding(String value) {
    return (jsonDecode(value) as List)
        .map((item) => (item as num).toDouble())
        .toList();
  }
}
