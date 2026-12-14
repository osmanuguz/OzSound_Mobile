import 'package:flutter_test/flutter_test.dart';
import 'package:ozsound_mobile/main.dart';
import 'package:ozsound_mobile/models/music_models.dart';
import 'package:ozsound_mobile/providers/music_provider.dart';

void main() {
  test('MusicProvider beğeni, yorum ve son dinlenenler geçmişini günceller', () async {
    final provider = MusicProvider(enableAudio: false);
    const testId = 'test-track-1';
    provider.publishTrack(
      Track(
        id: testId,
        title: 'Test Şarkı',
        artist: 'Osman Uğuz',
        genre: 'Akustik',
        durationSec: 150,
        plays: 1,
        likes: 0,
        waveform: const [0.3, 0.6, 0.4],
        comments: const [],
        createdAt: '2026-12-14',
        isUserUploaded: true,
      ),
    );
    final initialLikes = provider.tracks.first.likes;

    provider.toggleLike(testId);
    expect(provider.tracks.first.likedByMe, isTrue);
    expect(provider.tracks.first.likes, initialLikes + 1);

    provider.addComment(testId, 'Osman', 'Harika ses kalitesi', timestampSec: 15);
    expect(provider.tracks.first.comments.first.text, 'Harika ses kalitesi');
    expect(provider.tracks.first.comments.first.timestampSec, 15);

    await provider.playTrack(testId);
    expect(provider.recentlyPlayedIds.first, testId);
  });

  testWidgets('OzSoundApp ana ekranı ve sekmeleri render eder', (tester) async {
    await tester.pumpWidget(const OzSoundApp(enableAudio: false));
    await tester.pump();

    expect(find.text('OzSound'), findsOneWidget);
    expect(find.text('Keşfet'), findsOneWidget);
    expect(find.text('Kütüphane'), findsOneWidget);
    expect(find.text('Stüdyo'), findsOneWidget);
  });
}
