import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../library/data/models/song_entity.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../player/presentation/providers/driving_mode_provider.dart';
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
    _indexLibrary(ref.read(libraryProvider));
    _initializationFuture = _loadPlaylists();
    // Observe failures immediately, while keeping ready's original error.
    unawaited(_initializationFuture.then<void>((_) {},
        onError: (Object error, StackTrace stackTrace) {
      _initializationError = error;
      debugPrint('Playlist initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }));
    ref.listen<LibraryState>(libraryProvider, (previous, next) {
      if (next.tracks.isNotEmpty && !identical(previous?.tracks, next.tracks)) {
        _indexLibrary(next);
        unawaited(_enrichTracks());
      }
    });
  }

  final Ref ref;
  late final Future<void> _initializationFuture;
  Object? _initializationError;

  Future<void> get ready => _initializationFuture;
  Object? get initializationError => _initializationError;

  static Future<Isar>? _isarFuture;
  final Map<String, LocalAudioTrack> _libraryByPath = {};
  final Map<String, LocalAudioTrack> _libraryByFileName = {};
  static const _mediaChannel = MethodChannel(
    'com.djdev.spinplayer/media_management',
  );

  Future<UserPlaylist> createPlaylist(String name) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final isar = await _database();
    final entity = PlaylistEntity()
      ..name = name.trim()
      ..description = 'Playlist local personalizada'
      ..createdAt = DateTime.now();

    await isar.writeTxn(() async {
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      entity.id = await isar.playlistEntitys.put(entity);
    });

    final playlist = _toDomain(entity);
    state = [playlist, ...state.where((item) => item.id != playlist.id)];
    return playlist;
  }

  Future<UserPlaylist> createPlaylistWithTracks(
    String name,
    List<LocalAudioTrack> tracks,
  ) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final playlist = await createPlaylist(name);
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    await _saveTracks(playlist.id, tracks);
    return _findById(playlist.id) ?? playlist.copyWith(tracks: tracks);
  }

  Future<void> updatePlaylist(
      String playlistId, String name, String description) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final isarId = int.tryParse(playlistId);
    if (isarId == null) return;

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;

    final trimmedDescription = description.trim().isEmpty
        ? 'Playlist local personalizada'
        : description.trim();

    final isar = await _database();
    final entity = await isar.playlistEntitys.get(isarId);
    if (entity == null) return;

    entity
      ..name = trimmedName
      ..description = trimmedDescription;
    await isar.writeTxn(() {
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      return isar.playlistEntitys.put(entity);
    });

    state = [
      for (final playlist in state)
        if (playlist.id == playlistId)
          playlist.copyWith(
            name: trimmedName,
            description: trimmedDescription,
          )
        else
          playlist,
    ];
  }

  Future<void> deletePlaylist(String playlistId) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final isarId = int.tryParse(playlistId);
    if (isarId == null) return;

    final isar = await _database();
    await isar.writeTxn(() {
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      return isar.playlistEntitys.delete(isarId);
    });
    state = [
      for (final playlist in state)
        if (playlist.id != playlistId) playlist,
    ];
  }

  Future<void> removeTrack(String playlistId, String trackPath) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    await removeTracks(playlistId, {trackPath});
  }

  Future<void> addTracksToPlaylist(
    String playlistId,
    List<LocalAudioTrack> tracks,
  ) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final playlist = _findById(playlistId);
    if (playlist == null || tracks.isEmpty) return;
    final paths = playlist.tracks.map((track) => track.path).toSet();
    final updatedTracks = [...playlist.tracks];
    for (final track in tracks) {
      if (paths.add(track.path)) updatedTracks.add(track);
    }
    await _saveTracks(playlistId, updatedTracks);
  }

  Future<void> removeTracks(
    String playlistId,
    Set<String> trackPaths,
  ) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    if (trackPaths.isEmpty) return;
    final playlist = _findById(playlistId);
    if (playlist == null) return;

    final tracks = [
      for (final track in playlist.tracks)
        if (!trackPaths.contains(track.path)) track,
    ];

    await _saveTracks(playlistId, tracks);
  }

  Future<bool> deleteTrackFromDevice(String trackPath) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final managedImport = await _isManagedImport(trackPath);
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final deleted = managedImport
        ? await _deleteFile(trackPath)
        : Platform.isAndroid
            ? await _mediaChannel.invokeMethod<bool>(
                  'deleteAudioFile',
                  {'path': trackPath},
                ) ??
                false
            : await _deleteFile(trackPath);
    if (!deleted) return false;

    final affectedPlaylists = [
      for (final playlist in state)
        if (playlist.tracks.any((track) => track.path == trackPath))
          playlist.id,
    ];
    for (final playlistId in affectedPlaylists) {
      final playlist = _findById(playlistId);
      if (playlist == null) continue;
      await _saveTracks(
        playlistId,
        playlist.tracks
            .where((track) => track.path != trackPath)
            .toList(growable: false),
      );
    }
    await ref.read(libraryProvider.notifier).removeTrack(trackPath);
    return true;
  }

  Future<String> resolveDeviceLocation(String trackPath) async {
    if (!Platform.isAndroid) return trackPath;
    return await _mediaChannel.invokeMethod<String>(
          'getAudioLocation',
          {'path': trackPath},
        ) ??
        trackPath;
  }

  Future<bool> _deleteFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return true;
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    await file.delete();
    return true;
  }

  Future<List<LocalAudioTrack>?> reorderTrack(
      String playlistId, int oldIndex, int newIndex) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final playlist = _findById(playlistId);
    if (playlist == null) return null;

    final tracks = [...playlist.tracks];
    if (oldIndex < 0 || oldIndex >= tracks.length) return null;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= tracks.length || oldIndex == newIndex) {
      return null;
    }

    final track = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, track);
    try {
      await _saveTracks(playlistId, tracks);
      return List<LocalAudioTrack>.unmodifiable(tracks);
    } catch (_) {
      final current = _findById(playlistId);
      if (current != null &&
          _samePaths(
            current.tracks.map((track) => track.path).toList(growable: false),
            tracks.map((track) => track.path).toList(growable: false),
          )) {
        state = [
          for (final item in state)
            if (item.id == playlistId) playlist else item,
        ];
      }
      rethrow;
    }
  }

  Future<void> _loadPlaylists() async {
    final isar = await _database();
    final entities =
        await isar.playlistEntitys.where().sortByCreatedAtDesc().findAll();
    await _migrateTemporaryTracks(isar, entities);
    state = entities.map(_toDomain).toList(growable: false);
    if (_libraryByPath.isNotEmpty) await _enrichTracks();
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

  Future<PlaylistMp3LoadResult> pickFilesAndAddMp3(String playlistId) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final managedPaths = <String>[];
    final selectedTracks = await _pickMp3Files(managedPaths);
    try {
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    } catch (_) {
      await _cleanupImportDirectories(
        managedPaths.map((path) => File(path).parent),
      );
      rethrow;
    }
    if (selectedTracks.isEmpty) {
      return PlaylistMp3LoadResult(
        playlist: _findById(playlistId),
        isError: true,
        message: 'No se seleccionaron archivos MP3.',
      );
    }

    final playlist = _findById(playlistId);
    if (playlist == null) {
      await _cleanupImportDirectories(
        managedPaths.map((path) => File(path).parent),
      );
      return const PlaylistMp3LoadResult(
        playlist: null,
        isError: true,
        message: 'No se encontró la playlist.',
      );
    }

    final existingPaths = playlist.tracks.map((track) => track.path).toSet();
    final tracksToAdd = <LocalAudioTrack>[];
    for (final track in selectedTracks) {
      if (existingPaths.add(track.path)) tracksToAdd.add(track);
    }

    if (tracksToAdd.isEmpty) {
      return PlaylistMp3LoadResult(
        playlist: playlist,
        isError: true,
        message: 'Las pistas seleccionadas ya estaban en la playlist.',
      );
    }

    final updatedTracks = [...playlist.tracks, ...tracksToAdd];
    await _saveTracks(playlistId, updatedTracks);

    return PlaylistMp3LoadResult(
      playlist: _findById(playlistId),
      isError: false,
      message: tracksToAdd.length == selectedTracks.length
          ? 'Se agregaron ${tracksToAdd.length} pistas.'
          : 'Se agregaron ${tracksToAdd.length} pistas nuevas. ${selectedTracks.length - tracksToAdd.length} ya existían.',
    );
  }

  Future<List<LocalAudioTrack>> _pickMp3Files(
    List<String> managedPaths,
  ) async {
    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: 'Selecciona pistas MP3',
      type: FileType.custom,
      allowedExtensions: const ['mp3'],
      allowMultiple: true,
      withData: false,
    );

    ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
    if (result == null) return const [];

    final tracks = <LocalAudioTrack>[];
    try {
      for (final selectedFile in result.files) {
        final path = selectedFile.path;
        if (path == null || p.extension(path).toLowerCase() != '.mp3') continue;
        var devicePath = path;
        try {
          devicePath = await resolveDeviceLocation(path);
        } catch (_) {
          // Keep the selected path if MediaStore cannot resolve the original.
        }
        if (Platform.isAndroid) {
          final resolvedFileIsUsable = devicePath != path &&
              !_looksLikeCachePath(devicePath) &&
              await File(devicePath).exists();
          if (!resolvedFileIsUsable) {
            devicePath = await _copyToManagedStorage(
              path,
              selectedFile.name,
              interactive: true,
            );
            managedPaths.add(devicePath);
          }
        }
        tracks.add(_trackFromPath(devicePath));
      }
      return tracks;
    } catch (_) {
      await _cleanupImportDirectories(
        managedPaths.map((path) => File(path).parent),
      );
      rethrow;
    }
  }

  Future<void> _cleanupImportDirectories(
      Iterable<Directory> directories) async {
    // Only newly created import directories are passed here, even while driving.
    for (final directory in directories) {
      try {
        if (await directory.exists()) await directory.delete(recursive: true);
      } catch (error, stackTrace) {
        debugPrint('No se pudo limpiar el import ${directory.path}: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<String> _copyToManagedStorage(
    String sourcePath,
    String fileName, {
    bool interactive = false,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException(
          'No se encontró el archivo seleccionado', sourcePath);
    }
    final documents = await getApplicationDocumentsDirectory();
    var directory = Directory(
      p.join(
        documents.path,
        'imported_audio',
        DateTime.now().microsecondsSinceEpoch.toString(),
      ),
    );
    // Migrations must remain available even while driving mode is active.
    if (interactive) {
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      await directory.parent.create(recursive: true);
      ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      directory = await directory.parent.createTemp();
    } else {
      await directory.create(recursive: true);
    }
    try {
      final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final destination = p.join(directory.path, safeName);
      final partial = File('$destination.part');
      if (interactive) {
        ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      }
      await source.copy(partial.path);
      if (interactive) {
        ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      }
      final copied = await partial.rename(destination);
      if (interactive) {
        ensureDrivingActionsAllowed(ref.read(drivingModeProvider));
      }
      return copied.path;
    } catch (_) {
      if (interactive) await _cleanupImportDirectories([directory]);
      rethrow;
    }
  }

  Future<void> _migrateTemporaryTracks(
    Isar isar,
    List<PlaylistEntity> entities,
  ) async {
    final changed = <PlaylistEntity>[];
    final migratedPaths = <String, String>{};
    for (final entity in entities) {
      var entityChanged = false;
      final paths = <String>[];
      for (final path in entity.trackPaths) {
        var migratedPath = migratedPaths[path] ?? path;
        if (migratedPath == path && _looksLikeCachePath(path)) {
          final file = File(path);
          if (await file.exists()) {
            migratedPath = await _copyToManagedStorage(path, p.basename(path));
            migratedPaths[path] = migratedPath;
          }
        }
        paths.add(migratedPath);
        entityChanged |= migratedPath != path;
      }
      if (entityChanged) {
        entity.trackPaths = paths;
        changed.add(entity);
      }
    }
    if (changed.isEmpty) return;
    await isar.writeTxn(() async {
      await isar.playlistEntitys.putAll(changed);
    });
  }

  bool _looksLikeCachePath(String path) {
    final normalized = p.normalize(path).replaceAll('\\', '/');
    return normalized.contains('/cache/file_picker/') ||
        normalized.contains('/cache/');
  }

  Future<bool> _isManagedImport(String path) async {
    final documents = await getApplicationDocumentsDirectory();
    return p.isWithin(p.join(documents.path, 'imported_audio'), path);
  }

  LocalAudioTrack _trackFromPath(String path) {
    return _libraryTrackForPath(path) ??
        LocalAudioTrack(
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
          .map((path) =>
              _libraryTrackForPath(path) ??
              LocalAudioTrack(
                title: p.basenameWithoutExtension(path),
                path: path,
              ))
          .toList(growable: false),
    );
  }

  UserPlaylist? _findById(String playlistId) {
    for (final playlist in state) {
      if (playlist.id == playlistId) return playlist;
    }
    return null;
  }

  Future<void> _enrichTracks() async {
    final previousState = state;
    var stateChanged = false;
    final enrichedState = <UserPlaylist>[];
    for (final playlist in state) {
      final tracks = <LocalAudioTrack>[];
      for (final track in playlist.tracks) {
        final resolved = _libraryTrackForPath(track.path);
        if (resolved != null && !identical(resolved, track)) {
          tracks.add(resolved);
          stateChanged = true;
        } else {
          tracks.add(track);
        }
      }
      enrichedState.add(playlist.copyWith(tracks: tracks));
    }
    if (!stateChanged) return;
    state = enrichedState;

    final changed = <UserPlaylist>[];
    for (var index = 0; index < enrichedState.length; index++) {
      final previousPaths = previousState[index]
          .tracks
          .map((track) => track.path)
          .toList(growable: false);
      final updatedPaths = enrichedState[index]
          .tracks
          .map((track) => track.path)
          .toList(growable: false);
      if (!_samePaths(previousPaths, updatedPaths)) {
        changed.add(enrichedState[index]);
      }
    }
    if (changed.isEmpty) return;
    final isar = await _database();
    await isar.writeTxn(() async {
      for (final playlist in changed) {
        final id = int.tryParse(playlist.id);
        if (id == null) continue;
        final entity = await isar.playlistEntitys.get(id);
        if (entity == null) continue;
        entity.trackPaths =
            playlist.tracks.map((track) => track.path).toList(growable: false);
        await isar.playlistEntitys.put(entity);
      }
    });
  }

  LocalAudioTrack? _libraryTrackForPath(String path) {
    final exact = _libraryByPath[path];
    if (exact != null) return exact;
    if (p.normalize(path).replaceAll('\\', '/').contains('/imported_audio/')) {
      return null;
    }
    final fileName = p.basename(path).toLowerCase();
    return _libraryByFileName[fileName];
  }

  void _indexLibrary(LibraryState library) {
    _libraryByPath
      ..clear()
      ..addEntries(library.tracks.map((track) => MapEntry(track.path, track)));
    _libraryByFileName.clear();
    final ambiguousNames = <String>{};
    for (final track in library.tracks) {
      final fileName = p.basename(track.path).toLowerCase();
      if (_libraryByFileName.containsKey(fileName)) {
        ambiguousNames.add(fileName);
      } else {
        _libraryByFileName[fileName] = track;
      }
    }
    for (final fileName in ambiguousNames) {
      _libraryByFileName.remove(fileName);
    }
  }

  bool _samePaths(List<String> first, List<String> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }
}
