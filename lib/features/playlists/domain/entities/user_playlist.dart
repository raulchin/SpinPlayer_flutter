import 'local_audio_track.dart';

class UserPlaylist {
  const UserPlaylist({
    required this.id,
    required this.name,
    this.description = 'Playlist local personalizada',
    this.tracks = const [],
    this.isPersisted = true,
  });

  final String id;
  final String name;
  final String description;
  final List<LocalAudioTrack> tracks;
  final bool isPersisted;

  UserPlaylist copyWith({
    String? name,
    String? description,
    List<LocalAudioTrack>? tracks,
    bool? isPersisted,
  }) {
    return UserPlaylist(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      tracks: tracks ?? this.tracks,
      isPersisted: isPersisted ?? this.isPersisted,
    );
  }
}
