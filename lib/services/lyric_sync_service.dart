import 'dart:convert';
import 'dart:io';

const String kLyricsSyncEndpoint = 'https://ozsound-api.vercel.app/api/sync-lyrics';

bool hasTimedLyrics(String? lyrics) {
  if (lyrics == null || lyrics.trim().isEmpty) return false;
  return RegExp(r'^\s*\[\d{1,2}:\d{2}(?:\.\d+)?\]', multiLine: true).hasMatch(lyrics);
}

Future<String> requestGeminiLyricSync({
  required String trackId,
  String? lyrics,
}) async {
  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.postUrl(Uri.parse(kLyricsSyncEndpoint));
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode({
      'trackId': trackId,
      if (lyrics != null && lyrics.trim().isNotEmpty) 'lyrics': lyrics,
    })));
    final res = await req.close().timeout(const Duration(seconds: 180));
    final body = await res.transform(utf8.decoder).join();
    final json = jsonDecode(body) as Map<String, dynamic>;
    if (res.statusCode != 200 || json['lrc'] == null) {
      throw Exception(json['error']?.toString() ?? 'Senkronizasyon başarısız (${res.statusCode})');
    }
    return json['lrc'].toString();
  } finally {
    client.close(force: true);
  }
}
