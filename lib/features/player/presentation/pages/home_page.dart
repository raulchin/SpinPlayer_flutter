import 'package:flutter/material.dart';

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/track_art.dart';
import '../widgets/app_player_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({required this.onOpenPlaylists, super.key});

  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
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
            const SliverToBoxAdapter(child: DjHeader()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 104),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Hola, DJ Dev 🤘',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Disfruta tu musica favorita',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white.withValues(alpha: 0.68),
                        ),
                  ),
                  const SizedBox(height: 28),
                  const _FeaturedTrackCard(),
                  const SizedBox(height: 20),
                  _QuickActions(onOpenPlaylists: onOpenPlaylists),
                  const SizedBox(height: 28),
                  const _TrackSection(
                    title: 'Recién reproducido',
                    tracks: [
                      TrackArtData(
                          'Midnight Vibes', 'DJ Dev', TrackArtStyle.triangle),
                      TrackArtData(
                          'Rock Clásico', 'Rock', TrackArtStyle.guitar),
                      TrackArtData(
                          'Workout Mix', 'Electrónica', TrackArtStyle.runner),
                      TrackArtData(
                          'Verano 2025', 'Reggaeton', TrackArtStyle.beach),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const _TrackSection(
                    title: 'Recomendado para ti',
                    tracks: [
                      TrackArtData('Electro Night', 'EDM', TrackArtStyle.city),
                      TrackArtData('Salsa Hits', 'Salsa', TrackArtStyle.dance),
                      TrackArtData('Lo-Fi Focus', 'Lo-Fi', TrackArtStyle.lofi),
                      TrackArtData('Tech House', 'House', TrackArtStyle.dj),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _PlaylistCta(onTap: onOpenPlaylists),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedTrackCard extends StatelessWidget {
  const _FeaturedTrackCard();

  @override
  Widget build(BuildContext context) {
    return const AppPlayerCard();
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onOpenPlaylists});

  final VoidCallback onOpenPlaylists;

  @override
  Widget build(BuildContext context) {
    const actions = [
      (Icons.queue_music_rounded, 'Mis Playlists', 'Ver todas'),
      (Icons.equalizer_rounded, 'Explorar', 'Nuevos lanzamientos'),
      (Icons.favorite_border_rounded, 'Favoritas', 'Tus canciones'),
      (Icons.download_rounded, 'Descargas', 'Sin conexión'),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 680;
      final extraNarrow = constraints.maxWidth < 280;

      return GridView.builder(
        itemCount: actions.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: extraNarrow ? 1 : (compact ? 2 : 4),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          mainAxisExtent: compact ? 64 : 82,
        ),
        itemBuilder: (context, index) {
          final action = actions[index];
          return InkWell(
            onTap: index == 0 ? onOpenPlaylists : null,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                    colors: [Color(0xFF1A1D20), Color(0xFF101214)]),
              ),
              child: Row(
                children: [
                  Icon(action.$1, color: const Color(0xFFFF1124), size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(action.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            )),
                        const SizedBox(height: 4),
                        Text(action.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.62))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }
}

class _TrackSection extends StatelessWidget {
  const _TrackSection({required this.title, required this.tracks});

  final String title;
  final List<TrackArtData> tracks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            const Text('Ver todo',
                style: TextStyle(
                    color: Color(0xFFFF1124), fontWeight: FontWeight.w800)),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 188,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: tracks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) => _TrackCard(track: tracks[index]),
          ),
        ),
      ],
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track});

  final TrackArtData track;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171A1D), Color(0xFF0C0E10)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: TrackArt(style: track.style)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        )),
                    const SizedBox(height: 4),
                    Text(track.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62))),
                  ],
                ),
              ),
              const Icon(Icons.more_vert_rounded,
                  size: 22, color: Colors.white),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlaylistCta extends StatelessWidget {
  const _PlaylistCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          gradient: const LinearGradient(
              colors: [Color(0xFF181B1F), Color(0xFF0C0E10)]),
        ),
        child: Row(
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFF1124).withValues(alpha: 0.12),
                border: Border.all(
                    color: const Color(0xFFFF1124).withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.playlist_play_rounded,
                  color: Color(0xFFFF1124), size: 48),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tus playlists te esperan',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('Accede rapido a todas tus listas',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.65))),
                ],
              ),
            ),
            IconButton.filled(
              onPressed: onTap,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class TrackArtData {
  const TrackArtData(this.title, this.subtitle, this.style);

  final String title;
  final String subtitle;
  final TrackArtStyle style;
}
