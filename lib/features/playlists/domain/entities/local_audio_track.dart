class LocalAudioTrack {
  const LocalAudioTrack({
    required this.title,
    required this.path,
    this.artist = 'Archivo local',
    this.album = 'Sin álbum',
    this.genre = 'Sin género',
    this.year,
    this.trackNumber,
    this.durationMs = 0,
    this.durationLabel = '--:--',
    this.mediaStoreId,
    this.contentUri,
    this.folder,
  });

  final String title;
  final String path;
  final String artist;
  final String album;
  final String genre;
  final int? year;
  final int? trackNumber;
  final int durationMs;
  final String durationLabel;
  final int? mediaStoreId;
  final String? contentUri;
  final String? folder;

  LocalAudioTrack copyWith({
    String? title,
    String? path,
    String? artist,
    String? album,
    String? genre,
    int? year,
    int? trackNumber,
    int? durationMs,
    String? durationLabel,
    int? mediaStoreId,
    String? contentUri,
    String? folder,
  }) {
    return LocalAudioTrack(
      title: title ?? this.title,
      path: path ?? this.path,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      durationMs: durationMs ?? this.durationMs,
      durationLabel: durationLabel ?? this.durationLabel,
      mediaStoreId: mediaStoreId ?? this.mediaStoreId,
      contentUri: contentUri ?? this.contentUri,
      folder: folder ?? this.folder,
    );
  }
}
