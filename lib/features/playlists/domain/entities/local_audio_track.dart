class LocalAudioTrack {
  const LocalAudioTrack({
    required this.title,
    required this.path,
    this.artist = 'Archivo local',
    this.durationLabel = '--:--',
  });

  final String title;
  final String path;
  final String artist;
  final String durationLabel;
}
