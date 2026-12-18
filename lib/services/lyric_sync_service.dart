import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';

const String kLyricsSyncEndpoint = 'https://ozsound-api.vercel.app/api/sync-lyrics';

bool hasTimedLyrics(String? lyrics, {int? durationSec}) {
  if (lyrics == null || lyrics.trim().isEmpty) return false;
  final matches =
      RegExp(r'^\s*\[(\d{1,2}):(\d{2}(?:\.\d+)?)\]', multiLine: true).allMatches(lyrics).toList();
  if (matches.isEmpty) return false;
  final counts = <int, int>{};
  for (final m in matches) {
    final sec = int.parse(m.group(1)!) * 60.0 + double.parse(m.group(2)!);
    if (durationSec != null && durationSec > 10 && sec > durationSec + 2) return false;
    final key = sec.round();
    final next = (counts[key] ?? 0) + 1;
    if (next >= 3) return false;
    counts[key] = next;
  }
  return true;
}

Future<String> requestGeminiLyricSync({
  required String trackId,
  String? lyrics,
  int? durationSec,
}) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null || token.isEmpty) {
    throw Exception('Otomatik zamanlama için önce giriş yapmalısın.');
  }
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.postUrl(Uri.parse(kLyricsSyncEndpoint));
    req.headers.contentType = ContentType.json;
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    req.add(utf8.encode(jsonEncode({
      'trackId': trackId,
      if (lyrics != null && lyrics.trim().isNotEmpty) 'lyrics': lyrics,
      if (durationSec != null && durationSec > 0) 'durationSec': durationSec,
    })));
    final res = await req.close().timeout(const Duration(seconds: 180));
    final body = await res.transform(utf8.decoder).join();
    final json = jsonDecode(body) as Map<String, dynamic>;
    if (res.statusCode != 200 || json['lrc'] is! String) {
      throw Exception(json['error']?.toString() ?? 'Senkronizasyon başarısız (${res.statusCode})');
    }
    return json['lrc'].toString();
  } finally {
    client.close(force: true);
  }
}
