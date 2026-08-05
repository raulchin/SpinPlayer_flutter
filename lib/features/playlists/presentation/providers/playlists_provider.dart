import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../library/data/models/song_entity.dart';
import '../../data/models/playlist_entity.dart';
import '../../domain/entities/local_audio_track.dart';
import '../../domain/entities/user_playlist.dart';

final playlistsProvider =
    StateNotifierProvider<PlaylistsController, List<UserPlaylist>>(
  PlaylistsController.new,
);

class PlaylistMp3LoadResult {
  const PlaylistMp3LoadResult({
    required this.playlist,
    required this.message,
    required this.isError,
  });

  final UserPlaylist? playlist;
  final String message;
  final bool isError;
}

class PlaylistsController extends StateNotifier<List<UserPlaylist>> {
  PlaylistsController(this.ref) : super(const []) {
    _loadPlaylists();
  }

  final Ref ref;
  static Future<Isar>? _isarFuture;

  Future<UserPlaylist> createPlaylist(String name) async {
    final isar = await _database();
    final entity = PlaylistEntity()
      ..name = name.trim()
      ..description = 'Playlist local personalizada'
      ..createdAt = DateTime.now();

    await isar.writeTxn(() async {
      entity.id = await isar.playlistEntitys.put(entity);
    });

    final playlist = _toDomain(entity);
    state = [playlist, ...state.where((item) => item.id != playlist.id)];
    return playlist;
  }

  Future<void> deletePlaylist(String playlistId) async {
    final isarId = int.tryParse(playlistId);
    if (isarId == null) return;

    final isar = await _database();
    await isar.writeTxn(() => isar.playlistEntitys.delete(isarId));
    state = [
      for (final playlist in state)
        if (playlist.id != playlistId) playlist,
    ];
  }

  Future<void> removeTrack(String playlistId, String trackPath) async {
    final playlist = _findById(playlistId);
    if (playlist == null) return;

    final tracks = [
      for (final track in playlist.tracks)
        if (track.path != trackPath) track,
    ];

    await _saveTracks(playlistId, tracks);
  }

  Future<void> reorderTrack(
      String playlistId, int oldIndex, int newIndex) async {
    final playlist = _findById(playlistId);
    if (playlist == null) return;

    final tracks = [...playlist.tracks];
    if (oldIndex < 0 || oldIndex >= tracks.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= tracks.length) return;

    final track = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, track);
    await _saveTracks(playlistId, tracks);
  }

  Future<void> _loadPlaylists() async {
    final isar = await _database();
    final entities =
        await isar.playlistEntitys.where().sortByCreatedAtDesc().findAll();
    state = entities.map(_toDomain).toList(growable: false);
  }

  Future<Isar> _database() {
    return _isarFuture ??= _openDatabase();
  }

  Future<Isar> _openDatabase() async {
    final existing = Isar.getInstance('spin_player');
    if (existing != null) return existing;

    final directory = await getApplicationDocumentsDirectory();
    return Isar.open(
      [SongEntitySchema, PlaylistEntitySchema],
      directory: directory.path,
      name: 'spin_player',
    );
  }

  Future<PlaylistMp3LoadResult> pickFolderAndLoadMp3(String playlistId) async {
    final permissionGranted = await _ensureAudioPermission();
    if (!permissionGranted) {
      return PlaylistMp3LoadResult(
        playlist: _findById(playlistId),
        isError: true,
        message:
            'Permiso de audio denegado. Activa el permiso de música/audio para poder leer archivos MP3.',
      );
    }

    final selectedDirectory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Selecciona una carpeta con canciones MP3',
    );

    if (selectedDirectory == null) {
      return PlaylistMp3LoadResult(
        playlist: _findById(playlistId),
        isError: true,
        message: 'No se seleccionó ninguna carpeta.',
      );
    }

    var tracks = <LocalAudioTrack>[];
    final directory = Directory(selectedDirectory);

    try {
      if (directory.existsSync()) {
        tracks = directory
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .where((file) => p.extension(file.path).toLowerCase() == '.mp3')
            .map((file) => _trackFromPath(file.path))
            .toList();
      }
    } on FileSystemException {
      tracks = const [];
    }

    if (tracks.isEmpty) {
      tracks = await _pickMp3FilesFallback();
    }

    tracks
        .sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    if (tracks.isEmpty) {
      return PlaylistMp3LoadResult(
        playlist: _findById(playlistId),
        isError: true,
        message:
            'No pude leer archivos .mp3 desde esa carpeta. En Android algunas carpetas se abren con Scoped Storage y no entregan rutas directas. Prueba seleccionando los archivos MP3 en el selector que se abre o usa una carpeta pública como Music/Clasicos.',
      );
    }

    await _saveTracks(playlistId, tracks);

    final playlist = _findById(playlistId);
    return PlaylistMp3LoadResult(
      playlist: playlist,
      isError: false,
      message: 'Se cargaron ${tracks.length} canciones MP3.',
    );
  }

  Future<bool> _ensureAudioPermission() async {
    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted || audioStatus.isLimited) return true;

    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted || storageStatus.isLimited;
  }

  Future<List<LocalAudioTrack>> _pickMp3FilesFallback() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Selecciona archivos MP3',
      type: FileType.custom,
      allowedExtensions: const ['mp3'],
      allowMultiple: true,
      withData: false,
    );

    if (result == null) return const [];

    return result.files
        .map((file) => file.path)
        .whereType<String>()
        .where((path) => p.extension(path).toLowerCase() == '.mp3')
        .map(_trackFromPath)
        .toList(growable: false);
  }

  LocalAudioTrack _trackFromPath(String path) {
    return LocalAudioTrack(
      title: p.basenameWithoutExtension(path),
      path: path,
    );
  }

  Future<void> _saveTracks(
      String playlistId, List<LocalAudioTrack> tracks) async {
    state = [
      for (final playlist in state)
        if (playlist.id == playlistId)
          playlist.copyWith(tracks: tracks)
        else
          playlist,
    ];

    final isarId = int.tryParse(playlistId);
    if (isarId == null) return;

    final isar = await _database();
    final entity = await isar.playlistEntitys.get(isarId);
    if (entity == null) return;

    entity.trackPaths =
        tracks.map((track) => track.path).toList(growable: false);
    await isar.writeTxn(() => isar.playlistEntitys.put(entity));
  }

  UserPlaylist _toDomain(PlaylistEntity entity) {
    return UserPlaylist(
      id: entity.id.toString(),
      name: entity.name,
      description: entity.description,
      tracks: entity.trackPaths
          .map(
            (path) => LocalAudioTrack(
              title: p.basenameWithoutExtension(path),
              path: path,
            ),
          )
          .toList(growable: false),
    );
  }

  UserPlaylist? _findById(String playlistId) {
    for (final playlist in state) {
      if (playlist.id == playlistId) return playlist;
    }
    return null;
  }
}
