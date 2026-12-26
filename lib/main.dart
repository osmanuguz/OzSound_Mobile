import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/music_provider.dart';
import 'screens/home_screen.dart';
import 'services/cloud_sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.osmanuguz.ozsound_mobile.channel.audio',
      androidNotificationChannelName: 'OzSound Medya Oynatıcı',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      androidNotificationIcon: 'mipmap/ic_launcher',
    );
  } catch (e) {
    debugPrint('Arka plan medya servisi uyarısı: $e');
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase başlatma uyarısı: $e');
  }
  runApp(const OzSoundApp());
}

class OzSoundApp extends StatelessWidget {
  const OzSoundApp({super.key, this.enableAudio = true});

  final bool enableAudio;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<MusicProvider>(
          create: (_) => MusicProvider(enableAudio: enableAudio),
        ),
        ChangeNotifierProxyProvider<MusicProvider, CloudSyncService>(
          create: (ctx) => CloudSyncService(ctx.read<MusicProvider>()),
          update: (_, music, prev) => prev ?? CloudSyncService(music),
        ),
      ],
      child: Consumer<MusicProvider>(
        builder: (context, music, _) {
          final dark = music.darkMode;
          return MaterialApp(
            title: 'OzSound',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              brightness: dark ? Brightness.dark : Brightness.light,
              scaffoldBackgroundColor:
                  dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA),
              cardColor:
                  dark ? const Color(0xFF131316) : Colors.white,
              dividerColor:
                  dark ? const Color(0xFF1E1E22) : const Color(0xFFE5E7EB),
              appBarTheme: AppBarTheme(
                backgroundColor:
                    dark ? const Color(0xFF0B0B0D) : Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
              ),
              bottomSheetTheme: BottomSheetThemeData(
                backgroundColor:
                    dark ? const Color(0xFF0B0B0D) : Colors.white,
                surfaceTintColor: Colors.transparent,
              ),
              dialogTheme: DialogThemeData(
                backgroundColor:
                    dark ? const Color(0xFF131316) : Colors.white,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: dark
                        ? const Color(0xFF242429)
                        : const Color(0xFFE5E7EB),
                  ),
                ),
              ),
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFFFF5500),
                brightness: dark ? Brightness.dark : Brightness.light,
                surface: dark ? const Color(0xFF0B0B0D) : Colors.white,
              ),
            ),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
