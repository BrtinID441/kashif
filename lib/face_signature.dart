import 'dart:convert';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

Map<String, double> buildFaceSignature(Face face) {
  final box = face.boundingBox;
  final signature = <String, double>{
    'version': 1,
    'bbRatio': box.width / box.height,
    'headX': face.headEulerAngleX ?? 0,
    'headY': face.headEulerAngleY ?? 0,
    'headZ': face.headEulerAngleZ ?? 0,
  };

  const types = [
    FaceLandmarkType.leftEye,
    FaceLandmarkType.rightEye,
    FaceLandmarkType.noseBase,
    FaceLandmarkType.leftMouth,
    FaceLandmarkType.rightMouth,
    FaceLandmarkType.bottomMouth,
  ];

  final points = <FaceLandmarkType, List<double>>{};
  for (final type in types) {
    final landmark = face.landmarks[type];
    if (landmark == null) {
      signature['lm_${type.name}_x'] = -1;
      signature['lm_${type.name}_y'] = -1;
      continue;
    }
    final point = [
      (landmark.position.x - box.left) / box.width,
      (landmark.position.y - box.top) / box.height,
    ];
    points[type] = point;
    signature['lm_${type.name}_x'] = point[0];
    signature['lm_${type.name}_y'] = point[1];
  }

  double? distance(FaceLandmarkType a, FaceLandmarkType b) {
    final first = points[a];
    final second = points[b];
    if (first == null || second == null) return null;
    final dx = first[0] - second[0];
    final dy = first[1] - second[1];
    return dx * dx + dy * dy;
  }

  final pairs = [
    (FaceLandmarkType.leftEye, FaceLandmarkType.rightEye, 'eyes'),
    (FaceLandmarkType.leftEye, FaceLandmarkType.noseBase, 'leftEyeNose'),
    (FaceLandmarkType.rightEye, FaceLandmarkType.noseBase, 'rightEyeNose'),
    (FaceLandmarkType.leftMouth, FaceLandmarkType.rightMouth, 'mouth'),
  ];
  for (final pair in pairs) {
    final value = distance(pair.$1, pair.$2);
    signature['dist_${pair.$3}'] = value ?? -1;
  }

  return signature;
}

double compareFaceSignatures(Map<String, double> captured, String storedJson) {
  try {
    final decoded = jsonDecode(storedJson);
    if (decoded is! Map) return 0;
    final stored = decoded.map(
      (key, value) => MapEntry(key.toString(), (value as num).toDouble()),
    );

    if (stored['version'] == 1) {
      final keys = captured.keys.where(
        (key) => key != 'version' && stored.containsKey(key),
      );
      if (keys.isEmpty) return 0;

      var totalDifference = 0.0;
      var compared = 0;
      for (final key in keys) {
        final expected = captured[key]!;
        final actual = stored[key]!;
        if (expected < 0 || actual < 0) continue;
        totalDifference += (expected - actual).abs();
        compared++;
      }
      if (compared < 8) return 0;

      final averageDifference = totalDifference / compared;
      return 1 / (1 + averageDifference * 4);
    }

    var difference = 0.0;
    final ratioDifference =
        ((captured['bbWidth'] ?? 0) / (captured['bbHeight'] ?? 1) -
                (stored['bbWidth'] ?? 0) / (stored['bbHeight'] ?? 1))
            .abs();
    difference += ratioDifference;
    difference += ((captured['headZ'] ?? 0) - (stored['headZ'] ?? 0)).abs() /
        180;
    difference +=
        ((captured['smile'] ?? 0) - (stored['smile'] ?? 0)).abs();
    return 1 / (1 + difference * 2);
  } catch (_) {
    return 0;
  }
}
