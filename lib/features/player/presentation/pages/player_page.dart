import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/track_art.dart';
import '../../../../core/share/share_audio_track.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../playlists/domain/entities/user_playlist.dart';
import '../../../playlists/presentation/pages/playlists_page.dart';
import '../providers/audio_player_provider.dart';
import '../widgets/app_player_card.dart';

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
    final currentTrack =
        ref.watch(audioPlaybackProvider).currentTrack ?? widget.track;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020203), Color(0xFF080A0D), Color(0xFF020203)],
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
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.list_rounded),
                        label: const Text('Playlists'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.12)),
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
                    const AppPlayerCard(compact: true),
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
                    Text('Siguiente en la cola',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 12),
                    _QueueTile(playlist: widget.playlist),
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

class _ActionStrip extends StatelessWidget {
  const _ActionStrip({required this.track, required this.onOpenPlaylists});

  final LocalAudioTrack track;
  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context) {
    final actions = [
      _PlayerAction(Icons.favorite_border_rounded, 'Agregar a\nfavoritos'),
      _PlayerAction(Icons.share_rounded, 'Compartir',
          onTap: () => shareAudioTrack(track)),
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

class _QueueTile extends StatelessWidget {
  const _QueueTile({required this.playlist});

  final UserPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final next = playlist.tracks.length > 1 ? playlist.tracks[1] : null;

    return Container(
      height: 70,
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
                Text(next?.artist ?? playlist.name,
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
