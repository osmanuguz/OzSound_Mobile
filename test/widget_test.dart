import 'package:flutter_test/flutter_test.dart';
import 'package:ozsound_mobile/main.dart';
import 'package:ozsound_mobile/providers/music_provider.dart';

void main() {
  test('MusicProvider beğeni, yorum ve son dinlenenler geçmişini günceller', () async {
    final provider = MusicProvider(enableAudio: false);
    final firstId = provider.tracks.first.id;
    final initialLikes = provider.tracks.first.likes;

    provider.toggleLike(firstId);
    expect(provider.tracks.first.likedByMe, isTrue);
    expect(provider.tracks.first.likes, initialLikes + 1);

    provider.addComment(firstId, 'Osman', 'Harika ses kalitesi', timestampSec: 15);
    expect(provider.tracks.first.comments.first.text, 'Harika ses kalitesi');
    expect(provider.tracks.first.comments.first.timestampSec, 15);

    await provider.playTrack(firstId);
    expect(provider.recentlyPlayedIds.first, firstId);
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
