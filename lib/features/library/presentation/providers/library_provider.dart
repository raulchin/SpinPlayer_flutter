import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../player/presentation/providers/driving_mode_provider.dart';

final libraryProvider =
    StateNotifierProvider<LibraryController, LibraryState>((ref) {
  return LibraryController(ref);
});

class LibraryState {
  const LibraryState({
    this.tracks = const [],
    this.favoritePaths = const {},
    this.recentPaths = const [],
    this.playCounts = const {},
    this.recentQueries = const [],
    this.loading = false,
    this.error,
  });

  final List<LocalAudioTrack> tracks;
  final Set<String> favoritePaths;
  final List<String> recentPaths;
  final Map<String, int> playCounts;
  final List<String> recentQueries;
  final bool loading;
  final String? error;

  LibraryState copyWith({
    List<LocalAudioTrack>? tracks,
    Set<String>? favoritePaths,
    List<String>? recentPaths,
    Map<String, int>? playCounts,
    List<String>? recentQueries,
    bool? loading,
    String? error,
    bool clearError = false,
  }) {
    return LibraryState(
      tracks: tracks ?? this.tracks,
      favoritePaths: favoritePaths ?? this.favoritePaths,
      recentPaths: recentPaths ?? this.recentPaths,
      playCounts: playCounts ?? this.playCounts,
      recentQueries: recentQueries ?? this.recentQueries,
      loading: loading ?? this.loading,
      error: clearError ? null : error ?? this.error,
    );
  }

  LocalAudioTrack? trackByPath(String path) {
    for (final track in tracks) {
      if (track.path == path) return track;
    }
    return null;
  }

  List<LocalAudioTrack> get favorites => tracks
      .where((track) => favoritePaths.contains(track.path))
      .toList(growable: false);

  List<LocalAudioTrack> get recentlyPlayed => recentPaths
      .map(trackByPath)
      .whereType<LocalAudioTrack>()
      .toList(growable: false);

  List<LocalAudioTrack> get mostPlayed {
    final result = tracks
        .where((track) => (playCounts[track.path] ?? 0) > 0)
        .toList(growable: false);
    result.sort(
        (a, b) => (playCounts[b.path] ?? 0).compareTo(playCounts[a.path] ?? 0));
    return result;
  }
}

class LibraryController extends StateNotifier<LibraryState> {
  LibraryController(this.ref) : super(const LibraryState()) {
    _initialization = _initialize();
    ref.listen(drivingModeProvider, (_, next) {
      if (next == DrivingModeState.normal && state.tracks.isEmpty) {
        unawaited(scan());
      }
    });
  }

  final Ref ref;
  static const _favoritesKey = 'library_favorites_v1';
  static const _recentKey = 'library_recent_v1';
  static const _countsKey = 'library_play_counts_v1';
  static const _queriesKey = 'library_search_queries_v1';
  final OnAudioQuery _audioQuery = OnAudioQuery();
  late final Future<void> _initialization;

  Future<void> _initialize() async {
    final preferences = await SharedPreferences.getInstance();
    state = state.copyWith(
      favoritePaths: preferences.getStringList(_favoritesKey)?.toSet() ?? {},
      recentPaths: preferences.getStringList(_recentKey) ?? const [],
      recentQueries: preferences.getStringList(_queriesKey) ?? const [],
      playCounts: _decodeCounts(preferences.getString(_countsKey)),
    );
    await scan();
  }

  Future<void> scan() async {
    if (state.loading) return;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final audioPermission =
          ref.read(drivingModeProvider) == DrivingModeState.normal
              ? await Permission.audio.request()
              : await Permission.audio.status;
      var granted = audioPermission.isGranted || audioPermission.isLimited;
      if (!granted) {
        final storagePermission =
            ref.read(drivingModeProvider) == DrivingModeState.normal
                ? await Permission.storage.request()
                : await Permission.storage.status;
        granted = storagePermission.isGranted || storagePermission.isLimited;
      }
      if (!granted) {
        state = state.copyWith(
          loading: false,
          error: 'Se necesita permiso para leer la música del dispositivo.',
        );
        return;
      }

      final songs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );
      final tracks = songs
          .where((song) => song.isMusic == true && song.data.isNotEmpty)
          .map(_fromSong)
          .toList(growable: false);
      state = state.copyWith(tracks: tracks, loading: false, clearError: true);
    } catch (error) {
      state = state.copyWith(
        loading: false,
        error: 'No se pudo escanear la biblioteca: $error',
      );
    }
  }

  Future<void> toggleFavorite(String path) async {
    await _initialization;
    final favorites = Set<String>.of(state.favoritePaths);
    if (!favorites.add(path)) favorites.remove(path);
    state = state.copyWith(favoritePaths: favorites);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_favoritesKey, favorites.toList());
  }

  Future<void> recordPlayback(LocalAudioTrack track) async {
    await _initialization;
    final recent = [
      track.path,
      ...state.recentPaths.where((path) => path != track.path),
    ].take(100).toList(growable: false);
    final counts = Map<String, int>.of(state.playCounts);
    counts[track.path] = (counts[track.path] ?? 0) + 1;
    final tracks = state.trackByPath(track.path) == null
        ? [...state.tracks, track]
        : state.tracks;
    state = state.copyWith(
      tracks: tracks,
      recentPaths: recent,
      playCounts: counts,
    );
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setStringList(_recentKey, recent),
      preferences.setString(_countsKey, jsonEncode(counts)),
    ]);
  }

  Future<void> addRecentQuery(String query) async {
    await _initialization;
    final normalized = query.trim();
    if (normalized.isEmpty) return;
    final queries = [
      normalized,
      ...state.recentQueries.where(
        (item) => item.toLowerCase() != normalized.toLowerCase(),
      ),
    ].take(8).toList(growable: false);
    state = state.copyWith(recentQueries: queries);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_queriesKey, queries);
  }

  Future<void> clearRecentQueries() async {
    await _initialization;
    state = state.copyWith(recentQueries: const []);
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_queriesKey);
  }

  Future<void> removeTrack(String path) async {
    await _initialization;
    final tracks = state.tracks
        .where((track) => track.path != path)
        .toList(growable: false);
    final favorites = Set<String>.of(state.favoritePaths)..remove(path);
    final recent = state.recentPaths
        .where((recentPath) => recentPath != path)
        .toList(growable: false);
    final counts = Map<String, int>.of(state.playCounts)..remove(path);
    state = state.copyWith(
      tracks: tracks,
      favoritePaths: favorites,
      recentPaths: recent,
      playCounts: counts,
    );
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.setStringList(_favoritesKey, favorites.toList()),
      preferences.setStringList(_recentKey, recent),
      preferences.setString(_countsKey, jsonEncode(counts)),
    ]);
  }

  LocalAudioTrack _fromSong(SongModel song) {
    final duration = song.duration ?? 0;
    final yearValue = '${song.getMap['year'] ?? ''}';
    return LocalAudioTrack(
      title: _clean(song.title, song.displayNameWOExt),
      path: song.data,
      artist: _clean(song.artist, 'Artista desconocido'),
      album: _clean(song.album, 'Sin álbum'),
      genre: _clean(song.genre, 'Sin género'),
      year: int.tryParse(yearValue),
      trackNumber: song.track == null ? null : song.track! % 1000,
      durationMs: duration,
      durationLabel: _formatDuration(duration),
      mediaStoreId: song.id,
      contentUri: song.uri,
      folder: p.dirname(song.data),
    );
  }

  String _clean(String? value, String fallback) {
    if (value == null || value.trim().isEmpty || value == '<unknown>') {
      return fallback;
    }
    return value.trim();
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Map<String, int> _decodeCounts(String? value) {
    if (value == null || value.isEmpty) return {};
    try {
      final decoded = jsonDecode(value) as Map<String, dynamic>;
      return decoded.map((key, count) => MapEntry(key, count as int));
    } catch (_) {
      return {};
    }
  }
}
