import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../../core/ui/dj_header.dart';
import '../../../player/presentation/providers/audio_player_provider.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../playlists/presentation/pages/playlist_detail_page.dart';
import '../../../playlists/presentation/providers/playlists_provider.dart';
import '../providers/library_provider.dart';
import '../widgets/audio_artwork.dart';

enum _LibraryView { songs, albums, artists, genres, folders }

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _searchController = TextEditingController();
  final Set<String> _selectedPaths = {};
  _LibraryView _view = _LibraryView.songs;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final playlists = ref.watch(playlistsProvider);
    final normalized = _query.trim().toLowerCase();
    final tracks = normalized.isEmpty
        ? library.tracks
        : library.tracks.where((track) {
            return track.title.toLowerCase().contains(normalized) ||
                track.artist.toLowerCase().contains(normalized) ||
                track.album.toLowerCase().contains(normalized) ||
                track.genre.toLowerCase().contains(normalized);
          }).toList(growable: false);
    final matchingPlaylists = normalized.isEmpty
        ? const <dynamic>[]
        : playlists
            .where((playlist) =>
                playlist.name.toLowerCase().contains(normalized) ||
                playlist.description.toLowerCase().contains(normalized))
            .toList(growable: false);
    final groupEntries = _view == _LibraryView.songs
        ? const <MapEntry<String, List<LocalAudioTrack>>>[]
        : _groupsFor(tracks, _view).entries.toList(growable: false);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: ref.read(libraryProvider.notifier).scan,
          child: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: DjHeader()),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Explorar biblioteca',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Actualizar biblioteca',
                          onPressed: library.loading
                              ? null
                              : ref.read(libraryProvider.notifier).scan,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SearchBar(
                      controller: _searchController,
                      hintText: 'Canciones, artistas, álbumes o playlists',
                      leading: const Icon(Icons.search_rounded),
                      trailing: [
                        if (_query.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                      ],
                      onChanged: (value) => setState(() => _query = value),
                      onSubmitted: (value) => ref
                          .read(libraryProvider.notifier)
                          .addRecentQuery(value),
                    ),
                    if (_query.isEmpty && library.recentQueries.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final query in library.recentQueries)
                            ActionChip(
                              avatar:
                                  const Icon(Icons.history_rounded, size: 18),
                              label: Text(query),
                              onPressed: () {
                                _searchController.text = query;
                                setState(() => _query = query);
                              },
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.delete_sweep_rounded,
                                size: 18),
                            label: const Text('Limpiar'),
                            onPressed: ref
                                .read(libraryProvider.notifier)
                                .clearRecentQueries,
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (_selectedPaths.isNotEmpty) ...[
                      _LibrarySelectionToolbar(
                        selectedCount: _selectedPaths.length,
                        allVisibleSelected: tracks.isNotEmpty &&
                            _selectedPaths.containsAll(
                              tracks.map((track) => track.path),
                            ),
                        onClose: () => setState(_selectedPaths.clear),
                        onSelectAll: () => setState(() {
                          final visiblePaths =
                              tracks.map((track) => track.path).toSet();
                          if (_selectedPaths.containsAll(visiblePaths)) {
                            _selectedPaths.removeAll(visiblePaths);
                          } else {
                            _selectedPaths.addAll(visiblePaths);
                          }
                        }),
                        onAddToPlaylist: () => _addSelectedToPlaylist(tracks),
                        onCreatePlaylist: () =>
                            _createPlaylistFromSelection(tracks),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_query.isEmpty && _selectedPaths.isEmpty) ...[
                      Text('Para ti',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 10),
                      _SmartLists(library: library),
                      const SizedBox(height: 18),
                    ],
                    if (matchingPlaylists.isNotEmpty &&
                        _selectedPaths.isEmpty) ...[
                      Text('Playlists',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 8),
                      for (final playlist in matchingPlaylists)
                        ListTile(
                          leading: const Icon(Icons.queue_music_rounded),
                          title: Text(playlist.name),
                          subtitle: Text('${playlist.tracks.length} canciones'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PlaylistDetailPage(
                                initialPlaylist: playlist,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<_LibraryView>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                              value: _LibraryView.songs,
                              label: Text('Canciones')),
                          ButtonSegment(
                              value: _LibraryView.albums,
                              label: Text('Álbumes')),
                          ButtonSegment(
                              value: _LibraryView.artists,
                              label: Text('Artistas')),
                          ButtonSegment(
                              value: _LibraryView.genres,
                              label: Text('Géneros')),
                          ButtonSegment(
                              value: _LibraryView.folders,
                              label: Text('Carpetas')),
                        ],
                        selected: {_view},
                        onSelectionChanged: (selection) =>
                            setState(() => _view = selection.first),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              if (library.loading)
                const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (library.error != null && library.tracks.isEmpty)
                SliverToBoxAdapter(
                  child: _LibraryMessage(
                    icon: Icons.library_music_outlined,
                    message: library.error!,
                  ),
                )
              else if (tracks.isEmpty)
                const SliverToBoxAdapter(
                  child: _LibraryMessage(
                    icon: Icons.music_off_rounded,
                    message: 'No se encontraron canciones.',
                  ),
                )
              else if (_view == _LibraryView.songs)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  sliver: SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      return _LibraryTrackTile(
                        track: track,
                        queue: tracks,
                        isSelected: _selectedPaths.contains(track.path),
                        selectionMode: _selectedPaths.isNotEmpty,
                        onSelectionToggle: _toggleSelection,
                        onAddToPlaylist: (track) =>
                            _addTracksToPlaylist([track]),
                      );
                    },
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  sliver: SliverList.builder(
                    itemCount: groupEntries.length,
                    itemBuilder: (context, index) {
                      final group = groupEntries[index];
                      return _LibraryGroupTile(
                        name: group.key,
                        tracks: group.value,
                        selectedPaths: _selectedPaths,
                        onSelectionToggle: _toggleSelection,
                        onAddToPlaylist: (track) =>
                            _addTracksToPlaylist([track]),
                      );
                    },
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleSelection(String path) {
    setState(() {
      if (!_selectedPaths.add(path)) _selectedPaths.remove(path);
    });
  }

  List<LocalAudioTrack> _selectedTracks(List<LocalAudioTrack> visibleTracks) {
    final byPath = {
      for (final track in ref.read(libraryProvider).tracks) track.path: track,
    };
    return _selectedPaths
        .map((path) => byPath[path])
        .whereType<LocalAudioTrack>()
        .toList(growable: false);
  }

  Future<void> _addSelectedToPlaylist(
    List<LocalAudioTrack> visibleTracks,
  ) async {
    await _addTracksToPlaylist(_selectedTracks(visibleTracks));
  }

  Future<void> _addTracksToPlaylist(List<LocalAudioTrack> tracks) async {
    if (tracks.isEmpty) return;
    final playlists = ref.read(playlistsProvider);
    if (playlists.isEmpty) {
      await _createPlaylist(tracks);
      return;
    }
    final playlistId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(
          tracks.length == 1
              ? 'Agregar a una playlist'
              : 'Agregar ${tracks.length} canciones',
        ),
        children: [
          for (final playlist in playlists)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(playlist.id),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(playlist.name),
                subtitle: Text('${playlist.tracks.length} canciones'),
              ),
            ),
        ],
      ),
    );
    if (playlistId == null || !mounted) return;
    await ref
        .read(playlistsProvider.notifier)
        .addTracksToPlaylist(playlistId, tracks);
    if (!mounted) return;
    setState(_selectedPaths.clear);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tracks.length == 1
              ? 'Canción agregada a la playlist.'
              : '${tracks.length} canciones agregadas a la playlist.',
        ),
      ),
    );
  }

  Future<void> _createPlaylistFromSelection(
    List<LocalAudioTrack> visibleTracks,
  ) async {
    await _createPlaylist(_selectedTracks(visibleTracks));
  }

  Future<void> _createPlaylist(List<LocalAudioTrack> tracks) async {
    if (tracks.isEmpty) return;
    final controller = TextEditingController(text: 'Nueva playlist');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Crear playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    await ref
        .read(playlistsProvider.notifier)
        .createPlaylistWithTracks(name, tracks);
    if (!mounted) return;
    setState(_selectedPaths.clear);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Playlist "$name" creada con ${tracks.length} canciones.',
        ),
      ),
    );
  }

  Map<String, List<LocalAudioTrack>> _groupsFor(
    List<LocalAudioTrack> tracks,
    _LibraryView view,
  ) {
    final groups = <String, List<LocalAudioTrack>>{};
    for (final track in tracks) {
      final key = switch (view) {
        _LibraryView.albums => track.album,
        _LibraryView.artists => track.artist,
        _LibraryView.genres => track.genre,
        _LibraryView.folders => p.basename(track.folder ?? 'Sin carpeta'),
        _LibraryView.songs => 'Canciones',
      };
      groups.putIfAbsent(key, () => []).add(track);
    }
    for (final group in groups.values) {
      group.sort(
          (a, b) => (a.trackNumber ?? 9999).compareTo(b.trackNumber ?? 9999));
    }
    return Map.fromEntries(
      groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }
}

class _LibrarySelectionToolbar extends StatelessWidget {
  const _LibrarySelectionToolbar({
    required this.selectedCount,
    required this.allVisibleSelected,
    required this.onClose,
    required this.onSelectAll,
    required this.onAddToPlaylist,
    required this.onCreatePlaylist,
  });

  final int selectedCount;
  final bool allVisibleSelected;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onCreatePlaylist;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFF1124).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFF1124).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Cancelar selección',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: Text(
                  '$selectedCount ${selectedCount == 1 ? 'seleccionada' : 'seleccionadas'}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              TextButton.icon(
                onPressed: onSelectAll,
                icon: Icon(allVisibleSelected
                    ? Icons.deselect_rounded
                    : Icons.select_all_rounded),
                label: Text(allVisibleSelected ? 'Ninguna' : 'Todas'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onAddToPlaylist,
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text('Agregar a playlist'),
              ),
              FilledButton.icon(
                onPressed: onCreatePlaylist,
                icon: const Icon(Icons.create_new_folder_rounded),
                label: const Text('Crear playlist'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmartLists extends ConsumerWidget {
  const _SmartLists({required this.library});

  final LibraryState library;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = [
      ('Favoritos', Icons.favorite_rounded, library.favorites),
      (
        'Reproducidas recientemente',
        Icons.history_rounded,
        library.recentlyPlayed
      ),
      ('Más escuchadas', Icons.trending_up_rounded, library.mostPlayed),
    ];
    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: lists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = lists[index];
          return ActionChip(
            avatar: Icon(item.$2, color: const Color(0xFFFF1124)),
            label: SizedBox(
              width: 154,
              child: Text('${item.$1}\n${item.$3.length} canciones'),
            ),
            onPressed: item.$3.isEmpty
                ? null
                : () => ref.read(audioPlaybackProvider).playTrack(
                      item.$3.first,
                      queue: item.$3,
                      queueId: 'smart:${item.$1}',
                    ),
          );
        },
      ),
    );
  }
}

class _LibraryTrackTile extends ConsumerWidget {
  const _LibraryTrackTile({
    required this.track,
    required this.queue,
    required this.isSelected,
    required this.selectionMode,
    required this.onSelectionToggle,
    required this.onAddToPlaylist,
  });

  final LocalAudioTrack track;
  final List<LocalAudioTrack> queue;
  final bool isSelected;
  final bool selectionMode;
  final ValueChanged<String> onSelectionToggle;
  final ValueChanged<LocalAudioTrack> onAddToPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorite = ref.watch(
      libraryProvider
          .select((state) => state.favoritePaths.contains(track.path)),
    );
    final isActive = ref.watch(
      audioPlaybackProvider.select(
        (playback) => playback.currentTrack?.path == track.path,
      ),
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      selected: isSelected || isActive,
      selectedTileColor: const Color(0xFFFF1124).withValues(alpha: 0.16),
      selectedColor: isActive ? const Color(0xFFFF1124) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: isActive
            ? const BorderSide(color: Color(0xFFFF1124), width: 1.2)
            : BorderSide.none,
      ),
      leading:
          SizedBox(width: 52, height: 52, child: AudioArtwork(track: track)),
      title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${track.artist} · ${track.album} · ${track.durationLabel}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onLongPress: () => onSelectionToggle(track.path),
      onTap: () {
        if (selectionMode) {
          onSelectionToggle(track.path);
          return;
        }
        ref.read(audioPlaybackProvider).playTrack(
              track,
              queue: queue,
              queueId: 'library',
            );
      },
      trailing: selectionMode
          ? Checkbox(
              value: isSelected,
              onChanged: (_) => onSelectionToggle(track.path),
            )
          : Wrap(
              children: [
                IconButton(
                  tooltip:
                      favorite ? 'Quitar de favoritos' : 'Agregar a favoritos',
                  onPressed: () => ref
                      .read(libraryProvider.notifier)
                      .toggleFavorite(track.path),
                  icon: Icon(
                    favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: favorite ? const Color(0xFFFF1124) : null,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Más opciones',
                  onSelected: (action) {
                    if (action == 'playlist') {
                      onAddToPlaylist(track);
                    } else if (action == 'queue') {
                      ref.read(audioPlaybackProvider).addToQueue(track);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'playlist',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.playlist_add_rounded),
                        title: Text('Agregar a playlist'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'queue',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.queue_music_rounded),
                        title: Text('Agregar a la cola'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _LibraryGroupTile extends ConsumerWidget {
  const _LibraryGroupTile({
    required this.name,
    required this.tracks,
    required this.selectedPaths,
    required this.onSelectionToggle,
    required this.onAddToPlaylist,
  });

  final String name;
  final List<LocalAudioTrack> tracks;
  final Set<String> selectedPaths;
  final ValueChanged<String> onSelectionToggle;
  final ValueChanged<LocalAudioTrack> onAddToPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ExpansionTile(
        leading: SizedBox(
          width: 48,
          height: 48,
          child: AudioArtwork(track: tracks.first),
        ),
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${tracks.length} canciones'),
        trailing: IconButton(
          tooltip: 'Reproducir grupo',
          onPressed: () => ref.read(audioPlaybackProvider).playTrack(
                tracks.first,
                queue: tracks,
                queueId: 'library-group:$name',
              ),
          icon: const Icon(Icons.play_circle_fill_rounded,
              color: Color(0xFFFF1124)),
        ),
        children: [
          for (final track in tracks)
            _LibraryTrackTile(
              track: track,
              queue: tracks,
              isSelected: selectedPaths.contains(track.path),
              selectionMode: selectedPaths.isNotEmpty,
              onSelectionToggle: onSelectionToggle,
              onAddToPlaylist: onAddToPlaylist,
            ),
        ],
      ),
    );
  }
}

class _LibraryMessage extends StatelessWidget {
  const _LibraryMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 52, color: const Color(0xFFFF1124)),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
