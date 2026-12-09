import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDvW2nxdxHwG9Vy7A57iwFnvyDum-hE2qk',
    appId: '1:1002684591585:web:70824ba84efe34253776a0',
    messagingSenderId: '1002684591585',
    projectId: 'ozsound-b343b',
    authDomain: 'ozsound-b343b.firebaseapp.com',
    storageBucket: 'ozsound-b343b.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDvW2nxdxHwG9Vy7A57iwFnvyDum-hE2qk',
    appId: '1:1002684591585:android:a96f221c7c96dd223776a0',
    messagingSenderId: '1002684591585',
    projectId: 'ozsound-b343b',
    storageBucket: 'ozsound-b343b.firebasestorage.app',
  );
}
