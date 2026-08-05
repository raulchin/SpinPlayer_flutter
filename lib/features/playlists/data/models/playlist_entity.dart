import 'package:isar/isar.dart';

part 'playlist_entity.g.dart';

@Collection()
class PlaylistEntity {
  Id id = Isar.autoIncrement;

  @Index(caseSensitive: false)
  late String name;

  late String description;

  List<String> trackPaths = [];

  @Index()
  late DateTime createdAt;
}
