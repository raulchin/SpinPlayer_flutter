import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../../core/ui/track_art.dart';

class AudioArtwork extends StatelessWidget {
  const AudioArtwork({
    required this.track,
    this.borderRadius = 12,
    this.showPlay = false,
    super.key,
  });

  final LocalAudioTrack track;
  final double borderRadius;
  final bool showPlay;
  static final OnAudioQuery _audioQuery = OnAudioQuery();
  static final LinkedHashMap<int, Future<Uint8List?>> _artworkCache =
      LinkedHashMap();

  @override
  Widget build(BuildContext context) {
    final mediaStoreId = track.mediaStoreId;
    if (mediaStoreId == null) {
      return TrackArt(style: TrackArtStyle.dj, showPlay: showPlay);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: FutureBuilder<Uint8List?>(
        future: _artworkFor(mediaStoreId),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null || bytes.isEmpty) {
            return TrackArt(
              style: TrackArtStyle.dj,
              showPlay: showPlay,
            );
          }
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          );
        },
      ),
    );
  }

  Future<Uint8List?> _artworkFor(int id) {
    final cached = _artworkCache.remove(id);
    if (cached != null) {
      _artworkCache[id] = cached;
      return cached;
    }
    late final Future<Uint8List?> future;
    future = _audioQuery
        .queryArtwork(
          id,
          ArtworkType.AUDIO,
          format: ArtworkFormat.JPEG,
          size: 256,
          quality: 82,
        )
        .catchError((_) => null)
        .then((bytes) {
      // Remounted reorder rows must not show a loading frame for cached artwork.
      if (identical(_artworkCache[id], future)) {
        _artworkCache[id] = SynchronousFuture(bytes);
      }
      return bytes;
    });
    _artworkCache[id] = future;
    if (_artworkCache.length > 80) {
      _artworkCache.remove(_artworkCache.keys.first);
    }
    return future;
  }
}
