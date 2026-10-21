import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/track_art.dart';
import '../../../../core/share/share_audio_track.dart';
import '../../../library/presentation/providers/library_provider.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../playlists/domain/entities/user_playlist.dart';
import '../../../playlists/presentation/pages/playlists_page.dart';
import '../providers/audio_player_provider.dart';
import '../providers/driving_mode_provider.dart';
import '../widgets/app_player_card.dart';
import 'queue_page.dart';

class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage({
    required this.track,
    required this.playlist,
    this.startPlayback = true,
    super.key,
  });

  final LocalAudioTrack track;
  final UserPlaylist playlist;
  final bool startPlayback;

  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage> {
  @override
  void initState() {
    super.initState();
    if (!widget.startPlayback) return;
    Future.microtask(
      () => ref.read(audioPlaybackProvider).playTrack(
            widget.track,
            queue: widget.playlist.tracks,
            queueId: widget.playlist.id,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentTrack = ref.watch(
          audioPlaybackProvider.select((playback) => playback.currentTrack),
        ) ??
        widget.track;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [
                    Color(0xFF020203),
                    Color(0xFF080A0D),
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
                            onPressed: () => Navigator.of(context).pop(),
                            icon:
                                const Icon(Icons.arrow_back_rounded, size: 38),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 24),
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.list_rounded),
                            label: const Text('Playlists'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.08),
                              side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 38),
                sliver: SliverList.list(
                  children: [
                    const AppPlayerCard(),
                    const SizedBox(height: 18),
                    _ActionStrip(
                      track: currentTrack,
                      onOpenPlaylists: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PlaylistsPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    //const _LyricsCard(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Siguiente en la cola',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w900)),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const QueuePage(),
                            ),
                          ),
                          icon: const Icon(Icons.queue_music_rounded),
                          label: const Text('Editar cola'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const _QueueTile(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionStrip extends ConsumerWidget {
  const _ActionStrip({required this.track, required this.onOpenPlaylists});

  final LocalAudioTrack track;
  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorite = ref.watch(
      libraryProvider
          .select((state) => state.favoritePaths.contains(track.path)),
    );
    final actions = [
      _PlayerAction(
        favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        favorite ? 'Quitar de\nfavoritos' : 'Agregar a\nfavoritos',
        onTap: () =>
            ref.read(libraryProvider.notifier).toggleFavorite(track.path),
      ),
      _PlayerAction(Icons.share_rounded, 'Compartir',
          onTap: () => shareAudioTrack(
                track,
                mode: ref.read(drivingModeProvider),
              )),
      _PlayerAction(Icons.playlist_add_rounded, 'Ir a Playlists',
          onTap: onOpenPlaylists),
      _PlayerAction(Icons.download_rounded, 'Descargar'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        gradient: const LinearGradient(
            colors: [Color(0xFF181B1E), Color(0xFF101315)]),
      ),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            Expanded(
              child: InkWell(
                onTap: actions[i].onTap,
                borderRadius: BorderRadius.circular(14),
                child: Column(
                  children: [
                    Icon(actions[i].icon,
                        color: const Color(0xFFFF1124), size: 25),
                    const SizedBox(height: 5),
                    Text(actions[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            if (i != actions.length - 1)
              Container(
                  width: 1,
                  height: 42,
                  color: Colors.white.withValues(alpha: 0.1)),
          ],
        ],
      ),
    );
  }
}

class _PlayerAction {
  const _PlayerAction(this.icon, this.label, {this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
}

/*
class _LyricsCard extends StatelessWidget {
  const _LyricsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        gradient: const LinearGradient(
            colors: [Color(0xFF181B1E), Color(0xFF101315)]),
      ),
      child: Row(
        children: [
          const Icon(Icons.format_quote_rounded,
              color: Color(0xFFFF1124), size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Letra',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(
                    'Luces de neón, la ciudad despierta,\nel ritmo nos lleva, la noche es nuestra...',
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.68),
                        height: 1.35)),
              ],
            ),
          ),
          const Text('Ver toda la letra',
              style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFFFF1124),
                  fontWeight: FontWeight.w800)),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}*/

class _QueueTile extends ConsumerWidget {
  const _QueueTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(
      audioPlaybackProvider.select(
        (playback) => (
          queueVersion: playback.queueVersion,
          currentPath: playback.currentTrack?.path,
        ),
      ),
    );
    final playback = ref.read(audioPlaybackProvider);
    final queue = playback.currentQueue;
    final currentPath = playback.currentTrack?.path;
    final currentIndex = queue.indexWhere((track) => track.path == currentPath);
    final next = currentIndex >= 0 && currentIndex + 1 < queue.length
        ? queue[currentIndex + 1]
        : null;

    return Container(
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
            colors: [Color(0xFF181B1E), Color(0xFF101315)]),
      ),
      child: Row(
        children: [
          const SizedBox(
              width: 76,
              height: 54,
              child: TrackArt(style: TrackArtStyle.city)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(next?.title ?? 'No hay más canciones',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(next?.artist ?? 'Fin de la cola',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: Colors.white.withValues(alpha: 0.65))),
              ],
            ),
          ),
          const Icon(Icons.drag_handle_rounded, size: 26),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}
