class AppStrings {
  static const Map<String, Map<String, String>> _dict = {
    'tr': {
      'discover': 'Keşfet',
      'library': 'Kütüphane',
      'queue': 'Kuyruk',
      'playlists': 'Listeler',
      'studio': 'Stüdyo',
      'search': 'Şarkı veya sanatçı ara...',
      'signIn': 'Giriş',
      'all': 'Tümü',
      'following': 'Takip Ettiklerim',
      'likedTracks': 'Beğenilen Şarkılar',
      'recentlyPlayed': 'Son Dinlenenler',
      'settings': 'Oynatıcı Ayarları',
    },
    'en': {
      'discover': 'Discover',
      'library': 'Library',
      'queue': 'Queue',
      'playlists': 'Playlists',
      'studio': 'Studio',
      'search': 'Search tracks or artists...',
      'signIn': 'Sign In',
      'all': 'All',
      'following': 'Following',
      'likedTracks': 'Liked Tracks',
      'recentlyPlayed': 'Recently Played',
      'settings': 'Player Settings',
    },
  };

  static String of(String lang, String key) =>
      _dict[lang]?[key] ?? _dict['tr']![key] ?? key;
}
