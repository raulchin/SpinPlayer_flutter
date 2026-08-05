import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/track_art.dart';
import '../../../../core/share/share_audio_track.dart';
import '../../../player/presentation/providers/audio_player_provider.dart';
import '../../../player/presentation/widgets/mini_now_playing_bar.dart';
import '../../domain/entities/local_audio_track.dart';
import '../../domain/entities/user_playlist.dart';
import '../providers/playlists_provider.dart';

class PlaylistDetailPage extends ConsumerWidget {
  const PlaylistDetailPage({required this.initialPlaylist, super.key});

  final UserPlaylist initialPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider);
    final currentTrack = ref.watch(audioPlaybackProvider).currentTrack;
    final playlist =
        playlists.where((item) => item.id == initialPlaylist.id).firstOrNull ??
            initialPlaylist;

    return Scaffold(
      extendBody: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020203), Color(0xFF071012), Color(0xFF020203)],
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
                    Positioned(
                      left: 18,
                      top: 36,
                      child: IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded, size: 38),
                      ),
                    ),
                    Positioned(
                      right: 24,
                      top: 40,
                      child: IconButton(
                        onPressed: () => _loadFolder(context, ref, playlist.id),
                        icon: const Icon(Icons.playlist_add_rounded, size: 36),
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                sliver: SliverList.list(
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                height: 1,
                              ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Selecciona canciones desde una carpeta local',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white.withValues(alpha: 0.68)),
                    ),
                    const SizedBox(height: 14),
                    _PlaylistEditorCard(
                        playlist: playlist,
                        onPickFolder: () =>
                            _loadFolder(context, ref, playlist.id)),
                    const SizedBox(height: 14),
                    _SearchAndFilter(
                        onPickFolder: () =>
                            _loadFolder(context, ref, playlist.id)),
                    const SizedBox(height: 12),
                    const _CategoryChips(),
                    const SizedBox(height: 16),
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
                              _loadFolder(context, ref, playlist.id),
                          icon: const Icon(Icons.folder_open_rounded, size: 18),
                          label: const Text('Abrir carpeta'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (playlist.tracks.isEmpty)
                      const _EmptyFolderState()
                    else
                      _ReorderableTrackList(
                        playlist: playlist,
                        currentTrackPath: currentTrack?.path,
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.08),
                              side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08)),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Text('Cancelar',
                                style: TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w800)),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: playlist.tracks.isEmpty ? null : () {},
                            style: FilledButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13)),
                            label: const Text('Crear playlist',
                                style: TextStyle(fontSize: 14)),
                            icon: const Icon(Icons.arrow_forward_rounded),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const MiniNowPlayingBar(),
    );
  }

  Future<void> _loadFolder(
      BuildContext context, WidgetRef ref, String playlistId) async {
    final result = await ref
        .read(playlistsProvider.notifier)
        .pickFolderAndLoadMp3(playlistId);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        duration: Duration(seconds: result.isError ? 7 : 3),
        backgroundColor:
            result.isError ? const Color(0xFF3A1518) : const Color(0xFF171A1D),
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
              icon: const Icon(Icons.folder_open_rounded,
                  color: Color(0xFFFF1124)),
              label: const Text('Carpeta'),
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
  const _SearchAndFilter({required this.onPickFolder});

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
                  child: Text('Buscar canciones o artistas...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.58))),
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
          const Icon(Icons.folder_open_rounded,
              color: Color(0xFFFF1124), size: 48),
          const SizedBox(height: 14),
          Text('Abre una carpeta de tu dispositivo',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('Se listarán únicamente los archivos con extensión .mp3.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.65))),
        ],
      ),
    );
  }
}

class _ReorderableTrackList extends ConsumerWidget {
  const _ReorderableTrackList({
    required this.playlist,
    required this.currentTrackPath,
  });

  final UserPlaylist playlist;
  final String? currentTrackPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, index, animation) => Material(
        color: Colors.transparent,
        child: ScaleTransition(
            scale: Tween<double>(begin: 1, end: 1.02).animate(animation),
            child: child),
      ),
      itemCount: playlist.tracks.length,
      onReorder: (oldIndex, newIndex) async {
        final updatedTracks = _reorderedTracks(
          playlist.tracks,
          oldIndex,
          newIndex,
        );
        await ref
            .read(playlistsProvider.notifier)
            .reorderTrack(playlist.id, oldIndex, newIndex);
        await ref.read(audioPlaybackProvider).refreshActiveQueue(
              playlist.id,
              updatedTracks,
            );
      },
      itemBuilder: (context, index) => Padding(
        key: ValueKey(playlist.tracks[index].path),
        padding: const EdgeInsets.only(bottom: 8),
        child: _LocalTrackTile(
          index: index,
          track: playlist.tracks[index],
          playlist: playlist,
          isPlaying: playlist.tracks[index].path == currentTrackPath,
        ),
      ),
    );
  }

  List<LocalAudioTrack> _reorderedTracks(
      List<LocalAudioTrack> tracks, int oldIndex, int newIndex) {
    final updatedTracks = [...tracks];
    if (oldIndex < 0 || oldIndex >= updatedTracks.length) return updatedTracks;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= updatedTracks.length) return updatedTracks;

    final track = updatedTracks.removeAt(oldIndex);
    updatedTracks.insert(newIndex, track);
    return updatedTracks;
  }
}

class _LocalTrackTile extends ConsumerWidget {
  const _LocalTrackTile(
      {required this.index,
      required this.track,
      required this.playlist,
      required this.isPlaying});

  final int index;
  final LocalAudioTrack track;
  final UserPlaylist playlist;
  final bool isPlaying;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () {
        ref.read(audioPlaybackProvider).playTrack(
              track,
              queue: playlist.tracks,
              queueId: playlist.id,
            );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPlaying
                ? const Color(0xFFFF1124).withValues(alpha: 0.75)
                : Colors.white.withValues(alpha: 0.04),
          ),
          gradient: LinearGradient(
            colors: isPlaying
                ? const [Color(0xFF3A1218), Color(0xFF161013)]
                : const [Color(0xFF181B1E), Color(0xFF101315)],
          ),
          boxShadow: isPlaying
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
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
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
            PopupMenuButton<_TrackAction>(
              icon: const Icon(Icons.more_vert_rounded, size: 22),
              color: const Color(0xFF181B1E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              onSelected: (action) async {
                if (action == _TrackAction.share) {
                  await shareAudioTrack(track);
                  return;
                }
                if (action == _TrackAction.delete) {
                  await ref
                      .read(playlistsProvider.notifier)
                      .removeTrack(playlist.id, track.path);
                  await ref.read(audioPlaybackProvider).refreshActiveQueue(
                    playlist.id,
                    [
                      for (final playlistTrack in playlist.tracks)
                        if (playlistTrack.path != track.path) playlistTrack,
                    ],
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content:
                          Text('"${track.title}" eliminada de la playlist.'),
                      backgroundColor: const Color(0xFF171A1D),
                    ),
                  );
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _TrackAction.share,
                  child: Row(
                    children: [
                      Icon(Icons.share_rounded, color: Color(0xFFFF1124)),
                      SizedBox(width: 10),
                      Text('Compartir'),
                    ],
                  ),
                ),
                PopupMenuItem(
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
              ],
            ),
            ReorderableDragStartListener(
              index: index,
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

enum _TrackAction { share, delete }
