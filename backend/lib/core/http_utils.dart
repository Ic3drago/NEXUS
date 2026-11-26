import 'dart:convert';

import 'package:shelf/shelf.dart';

Response jsonOk(Object? data, {int statusCode = 200}) {
  return Response(
    statusCode,
    body: jsonEncode(data),
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

Response jsonError(int statusCode, String code, String message) {
  return Response(
    statusCode,
    body: jsonEncode({
      'error': {
        'code': code,
        'message': message,
      },
    }),
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<Map<String, dynamic>> readJsonBody(Request request) async {
  final raw = await request.readAsString();
  if (raw.trim().isEmpty) return <String, dynamic>{};
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Se esperaba un objeto JSON.');
  }
  return decoded;
}

/// Level progression table (1 to 20) inspired by Amino's REP curve.
int calculateLevelFromRep(int rep) {
  const thresholds = <int>[
    0,      // Lv 1
    20,     // Lv 2
    50,     // Lv 3
    100,    // Lv 4
    200,    // Lv 5
    350,    // Lv 6
    550,    // Lv 7
    850,    // Lv 8
    1250,   // Lv 9
    1800,   // Lv 10
    2500,   // Lv 11
    3500,   // Lv 12
    5000,   // Lv 13
    7000,   // Lv 14
    10000,  // Lv 15
    15000,  // Lv 16
    25000,  // Lv 17
    45000,  // Lv 18
    80000,  // Lv 19
    150000, // Lv 20
  ];
  var level = 1;
  for (var i = 0; i < thresholds.length; i++) {
    if (rep >= thresholds[i]) {
      level = i + 1;
    } else {
      break;
    }
  }
  return level.clamp(1, 20);
}

int nextLevelRepThreshold(int currentLevel) {
  const thresholds = <int>[
    0, 20, 50, 100, 200, 350, 550, 850, 1250, 1800,
    2500, 3500, 5000, 7000, 10000, 15000, 25000, 45000, 80000, 150000,
  ];
  if (currentLevel >= 20) return thresholds.last;
  return thresholds[currentLevel.clamp(1, 19)];
}

bool isStaffRole(String role) =>
    role == 'owner' || role == 'leader' || role == 'curator';

bool isLeaderRole(String role) => role == 'owner' || role == 'leader';
