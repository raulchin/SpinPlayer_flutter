import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/marquee_text.dart';
import '../../../library/presentation/widgets/audio_artwork.dart';
import '../../../playlists/domain/entities/user_playlist.dart';
import '../pages/player_page.dart';
import '../providers/audio_player_provider.dart';

class MiniNowPlayingBar extends ConsumerWidget {
  const MiniNowPlayingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      audioPlaybackProvider.select(
        (playback) => (
          track: playback.currentTrack,
          playing: playback.playing,
          hasPrevious: playback.hasPrevious,
          hasNext: playback.hasNext,
        ),
      ),
    );
    final playback = ref.read(audioPlaybackProvider);
    final track = state.track;
    if (track == null) return const SizedBox.shrink();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlayerPage(
                  track: track,
                  startPlayback: false,
                  playlist: UserPlaylist(
                    id: 'now-playing',
                    name: 'Reproduciendo ahora',
                    tracks: playback.currentQueue.isEmpty
                        ? [track]
                        : playback.currentQueue,
                    isPersisted: false,
                  ),
                ),
              ),
            );
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                colors: [Color(0xFF202326), Color(0xFF111315)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 40,
                    height: 40,
                    color: const Color(0xFF15171A),
                    child: AudioArtwork(track: track),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MarqueeText(
                        text: track.title,
                        minHeight: 18,
                        gapFactor: 0.55,
                        speed: 30,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: state.hasPrevious ? playback.playPrevious : null,
                  icon: const Icon(Icons.skip_previous_rounded, size: 22),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: playback.togglePlayPause,
                  icon: Icon(
                    state.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 26,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: state.hasNext ? playback.playNext : null,
                  icon: const Icon(Icons.skip_next_rounded, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
