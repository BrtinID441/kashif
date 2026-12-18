import 'dart:convert';
import 'dart:math';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

Map<String, double> buildFaceSignature(Face face) {
  const types = <FaceLandmarkType>[
    FaceLandmarkType.leftEye,
    FaceLandmarkType.rightEye,
    FaceLandmarkType.noseBase,
    FaceLandmarkType.leftMouth,
    FaceLandmarkType.rightMouth,
    FaceLandmarkType.bottomMouth,
  ];

  final points = <FaceLandmarkType, Point<double>>{};
  for (final type in types) {
    final landmark = face.landmarks[type];
    if (landmark == null) continue;
    points[type] = Point(
      landmark.position.x.toDouble(),
      landmark.position.y.toDouble(),
    );
  }

  final leftEye = points[FaceLandmarkType.leftEye];
  final rightEye = points[FaceLandmarkType.rightEye];
  if (leftEye == null || rightEye == null) {
    return {'version': 2};
  }

  final eyeDistance = leftEye.distanceTo(rightEye);
  if (eyeDistance < 1) return {'version': 2};

  final eyeMid = Point(
    (leftEye.x + rightEye.x) / 2,
    (leftEye.y + rightEye.y) / 2,
  );
  final eyeAngle = atan2(rightEye.y - leftEye.y, rightEye.x - leftEye.x);
  final cosAngle = cos(-eyeAngle);
  final sinAngle = sin(-eyeAngle);

  final signature = <String, double>{'version': 2};
  for (final type in types) {
    final point = points[type];
    if (point == null) continue;
    final translatedX = point.x - eyeMid.x;
    final translatedY = point.y - eyeMid.y;
    final canonicalX =
        (translatedX * cosAngle - translatedY * sinAngle) / eyeDistance;
    final canonicalY =
        (translatedX * sinAngle + translatedY * cosAngle) / eyeDistance;
    signature['${type.name}_x'] = canonicalX;
    signature['${type.name}_y'] = canonicalY;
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

    if (stored['version'] == 2) {
      final types = [
        'leftEye',
        'rightEye',
        'noseBase',
        'leftMouth',
        'rightMouth',
        'bottomMouth',
      ];
      var totalDistance = 0.0;
      var compared = 0;
      for (final type in types) {
        final xKey = '${type}_x';
        final yKey = '${type}_y';
        if (!captured.containsKey(xKey) ||
            !captured.containsKey(yKey) ||
            !stored.containsKey(xKey) ||
            !stored.containsKey(yKey)) {
          continue;
        }
        final dx = captured[xKey]! - stored[xKey]!;
        final dy = captured[yKey]! - stored[yKey]!;
        totalDistance += sqrt(dx * dx + dy * dy);
        compared++;
      }
      if (compared < 4) return 0;
      final averageDistance = totalDistance / compared;
      return 1 / (1 + averageDistance * 3);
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
