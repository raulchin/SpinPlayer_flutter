import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/spin_snack_bar.dart';
import '../../../../core/ui/track_art.dart';
import '../../../../core/share/share_audio_track.dart';
import '../../../library/presentation/widgets/audio_artwork.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../player/presentation/providers/audio_player_provider.dart';
import '../../../player/presentation/providers/driving_mode_provider.dart';
import '../../../player/presentation/widgets/mini_now_playing_bar.dart';
import '../../domain/entities/local_audio_track.dart';
import '../../domain/entities/user_playlist.dart';
import '../providers/playlists_provider.dart';

class PlaylistDetailPage extends ConsumerStatefulWidget {
  const PlaylistDetailPage({required this.initialPlaylist, super.key});

  final UserPlaylist initialPlaylist;

  @override
  ConsumerState<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends ConsumerState<PlaylistDetailPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isAddingTracks = false;
  final Set<String> _selectedTrackPaths = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    // Only the track list needs to rebuild when the order changes.
    ref.watch(playlistsProvider.select((playlists) {
      final playlist = playlists
              .where((item) => item.id == widget.initialPlaylist.id)
              .firstOrNull ??
          widget.initialPlaylist;
      return (
        playlist.name,
        playlist.description,
        playlist.tracks.length,
        normalizedQuery.isEmpty ? null : playlist.tracks,
      );
    }));
    final playlists = ref.read(playlistsProvider);
    final playlist = playlists
            .where((item) => item.id == widget.initialPlaylist.id)
            .firstOrNull ??
        widget.initialPlaylist;
    final filteredTracks = normalizedQuery.isEmpty
        ? playlist.tracks
        : playlist.tracks.where((track) {
            return track.title.toLowerCase().contains(normalizedQuery) ||
                track.artist.toLowerCase().contains(normalizedQuery);
          }).toList(growable: false);
    final dark = Theme.of(context).brightness == Brightness.dark;

    final visibleTrackPaths = filteredTracks.map((track) => track.path).toSet();

    return PopScope(
      canPop: _selectedTrackPaths.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedTrackPaths.isNotEmpty) {
          setState(_selectedTrackPaths.clear);
        }
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [
                          Color(0xFF020203),
                          Color(0xFF071012),
                          Color(0xFF020203),
                        ]
                      : const [
                          Color(0xFFF8F9FA),
                          Color(0xFFE9EEF0),
                          Color(0xFFF8F9FA),
                        ],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Stack(
                        children: [
                          const DjHeader(),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 18),
                                child: IconButton(
                                  onPressed: () {
                                    if (_selectedTrackPaths.isNotEmpty) {
                                      setState(_selectedTrackPaths.clear);
                                    } else {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                  icon: const Icon(Icons.arrow_back_rounded,
                                      size: 38),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 24),
                                child: IconButton(
                                  onPressed: () =>
                                      _addTracks(context, ref, playlist.id),
                                  icon: const Icon(Icons.playlist_add_rounded,
                                      size: 36),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      sliver: SliverList.list(
                        children: [
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Agrega pistas desde el explorador local del dispositivo',
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                    color:
                                        Colors.white.withValues(alpha: 0.68)),
                          ),
                          const SizedBox(height: 14),
                          _PlaylistEditorCard(
                              playlist: playlist,
                              onPickFolder: () =>
                                  _addTracks(context, ref, playlist.id)),
                          const SizedBox(height: 14),
                          _SearchAndFilter(
                            controller: _searchController,
                            query: _searchQuery,
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            onPickFolder: () =>
                                _addTracks(context, ref, playlist.id),
                          ),
                          const SizedBox(height: 12),
                          const _CategoryChips(),
                          const SizedBox(height: 16),
                          if (_selectedTrackPaths.isNotEmpty)
                            _TrackSelectionToolbar(
                              selectedCount: _selectedTrackPaths.length,
                              allVisibleSelected:
                                  visibleTrackPaths.isNotEmpty &&
                                      _selectedTrackPaths
                                          .containsAll(visibleTrackPaths),
                              onClose: () =>
                                  setState(_selectedTrackPaths.clear),
                              onSelectAll: () => setState(() {
                                if (_selectedTrackPaths
                                    .containsAll(visibleTrackPaths)) {
                                  _selectedTrackPaths
                                      .removeAll(visibleTrackPaths);
                                } else {
                                  _selectedTrackPaths.addAll(visibleTrackPaths);
                                }
                              }),
                              onDelete: () => _deleteSelectedTracks(playlist),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    playlist.tracks.isEmpty
                                        ? 'Canciones locales'
                                        : '${playlist.tracks.length} canciones encontradas',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w900),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      _addTracks(context, ref, playlist.id),
                                  icon: const Icon(Icons.library_add_rounded,
                                      size: 18),
                                  label: const Text('Agregar pistas'),
                                ),
                              ],
                            ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    if (playlist.tracks.isEmpty)
                      const SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverToBoxAdapter(child: _EmptyFolderState()),
                      )
                    else if (filteredTracks.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverToBoxAdapter(
                          child: _EmptySearchState(query: _searchQuery),
                        ),
                      )
                    else if (normalizedQuery.isNotEmpty)
                      _FilteredTrackList(
                        playlist: playlist,
                        tracks: filteredTracks,
                        selectedTrackPaths: _selectedTrackPaths,
                        onSelectionToggle: _toggleTrackSelection,
                      )
                    else
                      _ReorderableTrackList(
                        playlist: playlist,
                        selectedTrackPaths: _selectedTrackPaths,
                        onSelectionToggle: _toggleTrackSelection,
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 96),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.08),
                                  side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.08)),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                ),
                                child: const Text('Cancelar',
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed:
                                    playlist.tracks.isEmpty ? null : () {},
                                style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 13)),
                                label: const Text('Crear playlist',
                                    style: TextStyle(fontSize: 14)),
                                icon: const Icon(Icons.arrow_forward_rounded),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isAddingTracks) const _AddingTracksOverlay(),
          ],
        ),
        bottomNavigationBar: const MiniNowPlayingBar(),
      ),
    );
  }

  void _toggleTrackSelection(String trackPath) {
    setState(() {
      if (!_selectedTrackPaths.add(trackPath)) {
        _selectedTrackPaths.remove(trackPath);
      }
    });
  }

  Future<void> _deleteSelectedTracks(UserPlaylist playlist) async {
    final count = _selectedTrackPaths.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar de la playlist'),
        content: Text(
          '¿Quieres eliminar $count ${count == 1 ? 'pista' : 'pistas'} de "${playlist.name}"? '
          'Los archivos permanecerán en el dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final pathsToDelete = Set<String>.of(_selectedTrackPaths);
    await ref
        .read(playlistsProvider.notifier)
        .removeTracks(playlist.id, pathsToDelete);
    final updatedPlaylist = ref
        .read(playlistsProvider)
        .where((item) => item.id == playlist.id)
        .firstOrNull;
    if (updatedPlaylist != null) {
      await ref.read(audioPlaybackProvider).refreshActiveQueue(
            playlist.id,
            updatedPlaylist.tracks,
          );
    }
    if (!mounted) return;
    setState(_selectedTrackPaths.clear);
    ScaffoldMessenger.of(context).showSnackBar(
      spinSnackBar(
        message:
            '$count ${count == 1 ? 'pista eliminada' : 'pistas eliminadas'} de la playlist.',
      ),
    );
  }

  Future<void> _addTracks(
      BuildContext context, WidgetRef ref, String playlistId) async {
    if (_isAddingTracks) return;
    setState(() => _isAddingTracks = true);
    try {
      final result = await ref
          .read(playlistsProvider.notifier)
          .pickFilesAndAddMp3(playlistId);
      final updatedPlaylist = result.playlist;
      if (updatedPlaylist != null) {
        await ref.read(audioPlaybackProvider).refreshActiveQueue(
              playlistId,
              updatedPlaylist.tracks,
            );
      }
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        spinSnackBar(message: result.message, isError: result.isError),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        spinSnackBar(
          message: 'No se pudieron agregar las pistas. Intenta nuevamente.',
          isError: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _isAddingTracks = false);
    }
  }
}

class _AddingTracksOverlay extends StatelessWidget {
  const _AddingTracksOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.62),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              width: 230,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: const Color(0xFF181B1E),
                border: Border.all(color: const Color(0xFFFF1124), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF1124).withValues(alpha: 0.28),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Agregando pistas...',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Espera un momento',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaylistEditorCard extends StatelessWidget {
  const _PlaylistEditorCard(
      {required this.playlist, required this.onPickFolder});

  final UserPlaylist playlist;
  final VoidCallback onPickFolder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        final artSize = compact ? 116.0 : 156.0;

        final artwork = Column(
          children: [
            Container(
              width: artSize,
              height: artSize,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFFF1124), width: 2),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFFFF1124).withValues(alpha: 0.25),
                      blurRadius: 18)
                ],
              ),
              child: const TrackArt(style: TrackArtStyle.city, showPlay: false),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPickFolder,
              icon: const Icon(Icons.library_add_rounded,
                  color: Color(0xFFFF1124)),
              label: const Text('Pistas'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFF1124),
                side: const BorderSide(color: Color(0xFFFF1124)),
              ),
            ),
          ],
        );

        final fields = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nombre de la playlist',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.66))),
            const SizedBox(height: 6),
            _ReadOnlyField(text: playlist.name),
            const SizedBox(height: 10),
            Text('Descripción',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.66))),
            const SizedBox(height: 6),
            _ReadOnlyField(text: playlist.description, height: 58),
          ],
        );

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            gradient: const LinearGradient(
                colors: [Color(0xFF181B1E), Color(0xFF101315)]),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: artwork),
                    const SizedBox(height: 12),
                    fields,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    artwork,
                    const SizedBox(width: 26),
                    Expanded(child: fields),
                  ],
                ),
        );
      },
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.text, this.height = 58});

  final String text;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        color: Colors.white.withValues(alpha: 0.04),
      ),
      child: Text(
        text,
        maxLines: height > 60 ? 3 : 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

class _SearchAndFilter extends StatelessWidget {
  const _SearchAndFilter({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onPickFolder,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onPickFolder;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              gradient: const LinearGradient(
                  colors: [Color(0xFF1B1E21), Color(0xFF121416)]),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded,
                    color: Colors.white.withValues(alpha: 0.64), size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    textInputAction: TextInputAction.search,
                    style: Theme.of(context).textTheme.bodyMedium,
                    decoration: InputDecoration.collapsed(
                      hintText: 'Buscar canciones o artistas...',
                      hintStyle: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(
                              color: Colors.white.withValues(alpha: 0.58)),
                    ),
                  ),
                ),
                if (query.isNotEmpty)
                  InkWell(
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                    child: Icon(Icons.close_rounded,
                        color: Colors.white.withValues(alpha: 0.58), size: 20),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        InkWell(
          onTap: onPickFolder,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 54,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              gradient: const LinearGradient(
                  colors: [Color(0xFF202326), Color(0xFF121416)]),
            ),
            child: const Icon(Icons.tune_rounded, size: 24),
          ),
        ),
      ],
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips();

  @override
  Widget build(BuildContext context) {
    const chips = ['Recientes', 'DJ-DEV'];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < chips.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: i == 0
                      ? const Color(0xFFFF1124)
                      : Colors.white.withValues(alpha: 0.14)),
              color: i == 0
                  ? const Color(0xFFFF1124).withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.06),
              boxShadow: i == 0
                  ? [
                      BoxShadow(
                          color:
                              const Color(0xFFFF1124).withValues(alpha: 0.22),
                          blurRadius: 14)
                    ]
                  : null,
            ),
            child: Text(chips[i],
                style: TextStyle(
                    color: i == 0 ? const Color(0xFFFF1124) : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800)),
          ),
      ],
    );
  }
}

class _EmptyFolderState extends StatelessWidget {
  const _EmptyFolderState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        color: Colors.white.withValues(alpha: 0.04),
      ),
      child: Column(
        children: [
          const Icon(Icons.library_music_rounded,
              color: Color(0xFFFF1124), size: 48),
          const SizedBox(height: 14),
          Text('Agrega pistas desde tu dispositivo',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
              'Puedes seleccionar una pista, varias o todas desde el explorador local. Repite la acción para agregar pistas de otras carpetas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
        ],
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        color: Colors.white.withValues(alpha: 0.04),
      ),
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded,
              color: Color(0xFFFF1124), size: 40),
          const SizedBox(height: 10),
          Text(
            'Sin resultados para "$query"',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _TrackSelectionToolbar extends StatelessWidget {
  const _TrackSelectionToolbar({
    required this.selectedCount,
    required this.allVisibleSelected,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
  });

  final int selectedCount;
  final bool allVisibleSelected;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFF1124).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFF1124).withValues(alpha: 0.55),
        ),
      ),
      child: Row(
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
            icon: Icon(
              allVisibleSelected
                  ? Icons.deselect_rounded
                  : Icons.select_all_rounded,
            ),
            label: Text(allVisibleSelected ? 'Ninguna' : 'Todas'),
          ),
          const SizedBox(width: 4),
          IconButton.filled(
            tooltip: 'Eliminar de la playlist',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

class _FilteredTrackList extends ConsumerWidget {
  const _FilteredTrackList({
    required this.playlist,
    required this.tracks,
    required this.selectedTrackPaths,
    required this.onSelectionToggle,
  });

  final UserPlaylist playlist;
  final List<LocalAudioTrack> tracks;
  final Set<String> selectedTrackPaths;
  final ValueChanged<String> onSelectionToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverList.builder(
        itemCount: tracks.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _LocalTrackTile(
            index: index,
            track: tracks[index],
            playlist: playlist,
            playbackQueue: playlist.tracks,
            isSelected: selectedTrackPaths.contains(tracks[index].path),
            selectionMode: selectedTrackPaths.isNotEmpty,
            onSelectionToggle: onSelectionToggle,
            showDragHandle: false,
          ),
        ),
      ),
    );
  }
}

class _ReorderableTrackList extends ConsumerStatefulWidget {
  const _ReorderableTrackList({
    required this.playlist,
    required this.selectedTrackPaths,
    required this.onSelectionToggle,
  });

  final UserPlaylist playlist;
  final Set<String> selectedTrackPaths;
  final ValueChanged<String> onSelectionToggle;

  @override
  ConsumerState<_ReorderableTrackList> createState() =>
      _ReorderableTrackListState();
}

class _ReorderableTrackListState extends ConsumerState<_ReorderableTrackList> {
  bool _reorderInProgress = false;

  @override
  Widget build(BuildContext context) {
    final playlist = ref.watch(playlistsProvider.select((playlists) =>
        playlists.where((item) => item.id == widget.playlist.id).firstOrNull ??
        widget.playlist));
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverReorderableList(
        proxyDecorator: (child, index, animation) => Material(
          color: Colors.transparent,
          child: ScaleTransition(
              scale: Tween<double>(begin: 1, end: 1.02).animate(animation),
              child: child),
        ),
        itemCount: playlist.tracks.length,
        onReorder: _reorder,
        itemBuilder: (context, index) => Padding(
          key: ValueKey(playlist.tracks[index].path),
          padding: const EdgeInsets.only(bottom: 8),
          child: _LocalTrackTile(
            index: index,
            track: playlist.tracks[index],
            playlist: playlist,
            playbackQueue: playlist.tracks,
            isSelected:
                widget.selectedTrackPaths.contains(playlist.tracks[index].path),
            selectionMode: widget.selectedTrackPaths.isNotEmpty,
            onSelectionToggle: widget.onSelectionToggle,
            dragEnabled: !_reorderInProgress,
          ),
        ),
      ),
    );
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (_reorderInProgress) return;
    setState(() => _reorderInProgress = true);
    try {
      final updatedTracks = await ref
          .read(playlistsProvider.notifier)
          .reorderTrack(widget.playlist.id, oldIndex, newIndex);
      if (updatedTracks == null) return;
      await ref.read(audioPlaybackProvider).refreshActiveQueue(
            widget.playlist.id,
            updatedTracks,
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        spinSnackBar(
          message: 'No se pudo completar el nuevo orden de las pistas.',
          isError: true,
        ),
      );
    } finally {
      if (mounted) setState(() => _reorderInProgress = false);
    }
  }
}

class _LocalTrackTile extends ConsumerWidget {
  const _LocalTrackTile(
      {required this.index,
      required this.track,
      required this.playlist,
      required this.playbackQueue,
      required this.isSelected,
      required this.selectionMode,
      required this.onSelectionToggle,
      this.showDragHandle = true,
      this.dragEnabled = true});

  final int index;
  final LocalAudioTrack track;
  final UserPlaylist playlist;
  final List<LocalAudioTrack> playbackQueue;
  final bool isSelected;
  final bool selectionMode;
  final ValueChanged<String> onSelectionToggle;
  final bool showDragHandle;
  final bool dragEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(
      libraryProvider.select(
        (library) => library.favoritePaths.contains(track.path),
      ),
    );
    final isActive = ref.watch(
      audioPlaybackProvider.select(
        (playback) => playback.currentTrack?.path == track.path,
      ),
    );
    return InkWell(
      onTap: () {
        if (selectionMode) {
          onSelectionToggle(track.path);
          return;
        }
        ref.read(audioPlaybackProvider).playTrack(
              track,
              queue: playbackQueue,
              queueId: playlist.id,
            );
      },
      onLongPress: () => onSelectionToggle(track.path),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected || isActive
                ? const Color(0xFFFF1124).withValues(alpha: 0.75)
                : Colors.white.withValues(alpha: 0.04),
          ),
          gradient: LinearGradient(
            colors: isSelected
                ? const [Color(0xFF5A151E), Color(0xFF231014)]
                : isActive
                    ? const [Color(0xFF3A1218), Color(0xFF161013)]
                    : const [Color(0xFF181B1E), Color(0xFF101315)],
          ),
          boxShadow: isSelected || isActive
              ? [
                  BoxShadow(
                    color: const Color(0xFFFF1124).withValues(alpha: 0.22),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: AudioArtwork(track: track, borderRadius: 8),
            ),
            const SizedBox(width: 8),
            if (selectionMode) ...[
              Checkbox(
                value: isSelected,
                onChanged: (_) => onSelectionToggle(track.path),
                activeColor: const Color(0xFFFF1124),
                side: const BorderSide(color: Colors.white70, width: 1.5),
              ),
              const SizedBox(width: 2),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      )),
                  const SizedBox(height: 2),
                  Text(track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.65))),
                ],
              ),
            ),
            /*Text(track.durationLabel,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.65))),*/
            const SizedBox(width: 6),
            /*IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PlayerPage(track: track, playlist: playlist),
                  ),
                );
              },
              icon: const Icon(Icons.play_circle_outline_rounded,
                  color: Color(0xFFFF1124), size: 30),
            ),*/
            if (!selectionMode)
              PopupMenuButton<_TrackAction>(
                icon: const Icon(Icons.more_vert_rounded,
                    size: 22, color: Colors.white),
                color: const Color(0xFF181B1E),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (action) async {
                  if (action == _TrackAction.favorite) {
                    await ref
                        .read(libraryProvider.notifier)
                        .toggleFavorite(track.path);
                    return;
                  }
                  if (action == _TrackAction.share) {
                    await shareAudioTrack(
                      track,
                      mode: ref.read(drivingModeProvider),
                    );
                    return;
                  }
                  if (action == _TrackAction.properties) {
                    final deviceLocation = await ref
                        .read(playlistsProvider.notifier)
                        .resolveDeviceLocation(track.path);
                    if (!context.mounted) return;
                    await _showTrackProperties(
                      context,
                      track,
                      deviceLocation: deviceLocation,
                    );
                    return;
                  }
                  if (action == _TrackAction.delete) {
                    final updatedTracks = [
                      for (final playlistTrack in playlist.tracks)
                        if (playlistTrack.path != track.path) playlistTrack,
                    ];
                    await ref
                        .read(playlistsProvider.notifier)
                        .removeTrack(playlist.id, track.path);
                    await ref.read(audioPlaybackProvider).refreshActiveQueue(
                          playlist.id,
                          updatedTracks,
                        );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      spinSnackBar(
                        message: '"${track.title}" eliminada de la playlist.',
                      ),
                    );
                    return;
                  }
                  if (action == _TrackAction.deleteFromDevice) {
                    final confirmed = await _confirmDeviceDeletion(
                      context,
                      track,
                    );
                    if (!confirmed || !context.mounted) return;

                    try {
                      final deleted = await ref
                          .read(playlistsProvider.notifier)
                          .deleteTrackFromDevice(track.path);
                      if (!deleted || !context.mounted) return;
                      await ref
                          .read(audioPlaybackProvider)
                          .removeDeletedTrack(track.path);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        spinSnackBar(
                          message:
                              '"${track.title}" eliminada del dispositivo.',
                        ),
                      );
                    } catch (error) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        spinSnackBar(
                          message: 'No se pudo eliminar el archivo: $error',
                          isError: true,
                        ),
                      );
                    }
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _TrackAction.favorite,
                    child: Row(
                      children: [
                        Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: const Color(0xFFFF1124),
                        ),
                        const SizedBox(width: 10),
                        Text(isFavorite
                            ? 'Quitar de favoritos'
                            : 'Agregar a favoritos'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: _TrackAction.share,
                    child: Row(
                      children: [
                        Icon(Icons.share_rounded, color: Color(0xFFFF1124)),
                        SizedBox(width: 10),
                        Text('Compartir'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: _TrackAction.properties,
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: Color(0xFFFF1124)),
                        SizedBox(width: 10),
                        Text('Propiedades'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: _TrackAction.delete,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded,
                            color: Color(0xFFFF1124)),
                        SizedBox(width: 10),
                        Text('Eliminar'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: _TrackAction.deleteFromDevice,
                    child: Row(
                      children: [
                        Icon(Icons.delete_forever_rounded,
                            color: Color(0xFFFF1124)),
                        SizedBox(width: 10),
                        Text('Eliminar del dispositivo'),
                      ],
                    ),
                  ),
                ],
              ),
            if (showDragHandle && !selectionMode)
              ReorderableDragStartListener(
                index: index,
                enabled: dragEnabled,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(Icons.drag_handle_rounded,
                      size: 22, color: Colors.white70),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showTrackProperties(
  BuildContext context,
  LocalAudioTrack track, {
  required String deviceLocation,
}) async {
  final file = File(track.path);
  final exists = await file.exists();
  final stat = exists ? await file.stat() : null;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFFF1124)),
          SizedBox(width: 10),
          Text('Propiedades'),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PropertyRow(label: 'Título', value: track.title),
              _PropertyRow(label: 'Artista', value: track.artist),
              _PropertyRow(label: 'Álbum', value: track.album),
              _PropertyRow(label: 'Género', value: track.genre),
              _PropertyRow(
                label: 'Año',
                value: track.year?.toString() ?? 'No disponible',
              ),
              _PropertyRow(
                label: 'Pista',
                value: track.trackNumber?.toString() ?? 'No disponible',
              ),
              _PropertyRow(label: 'Duración', value: track.durationLabel),
              _PropertyRow(label: 'Archivo', value: p.basename(track.path)),
              _PropertyRow(
                label: 'Formato',
                value:
                    p.extension(track.path).replaceFirst('.', '').toUpperCase(),
              ),
              _PropertyRow(
                label: 'Tamaño',
                value:
                    stat == null ? 'No disponible' : _formatFileSize(stat.size),
              ),
              _PropertyRow(
                label: 'Modificado',
                value: stat == null
                    ? 'No disponible'
                    : _formatDateTime(stat.modified),
              ),
              _PropertyRow(
                label: 'Estado',
                value: exists ? 'Disponible' : 'Archivo no encontrado',
              ),
              const SizedBox(height: 8),
              Text(
                'Ubicación del archivo',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: const Color(0xFFFF1124),
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: SelectableText(
                  deviceLocation,
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1024) return '${kilobytes.toStringAsFixed(1)} KB';
  final megabytes = kilobytes / 1024;
  if (megabytes < 1024) return '${megabytes.toStringAsFixed(1)} MB';
  return '${(megabytes / 1024).toStringAsFixed(2)} GB';
}

String _formatDateTime(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(value.day)}/${twoDigits(value.month)}/${value.year} '
      '${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.62),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> _confirmDeviceDeletion(
  BuildContext context,
  LocalAudioTrack track,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Eliminar del dispositivo'),
          content: Text(
            '¿Quieres eliminar "${track.title}" permanentemente? '
            'También se quitará de todas las playlists. Esta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Eliminar'),
            ),
          ],
        ),
      ) ??
      false;
}

enum _TrackAction { favorite, share, properties, delete, deleteFromDevice }
