import 'package:isar/isar.dart';

part 'song_entity.g.dart';

@Collection()
class SongEntity {
  Id id = Isar.autoIncrement;

  @Index(caseSensitive: false)
  late String title;

  @Index(caseSensitive: false)
  String? artist;

  @Index(caseSensitive: false)
  String? album;

  @Index(unique: true, replace: true)
  late String path;

  late int durationMs;

  double? bpm;

  String? albumArtUri;

  @Index()
  late DateTime addedDate;
}
