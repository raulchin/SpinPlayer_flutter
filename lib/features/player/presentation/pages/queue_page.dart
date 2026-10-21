import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../library/presentation/providers/library_provider.dart';
import '../../../library/presentation/widgets/audio_artwork.dart';
import '../../../playlists/domain/entities/local_audio_track.dart';
import '../../../playlists/presentation/providers/playlists_provider.dart';
import '../providers/audio_player_provider.dart';

class QueuePage extends ConsumerWidget {
  const QueuePage({super.key});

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
    final tracks = playback.currentQueue;
    final currentPath = playback.currentTrack?.path;

    return Scaffold(
      appBar: AppBar(
        title: const Text('A continuación'),
        actions: [
          IconButton(
            tooltip: 'Agregar canción',
            onPressed: () => _addTrack(context, ref),
            icon: const Icon(Icons.playlist_add_rounded),
          ),
          IconButton(
            tooltip: 'Guardar como playlist',
            onPressed: tracks.isEmpty
                ? null
                : () => _saveAsPlaylist(context, ref, tracks),
            icon: const Icon(Icons.save_rounded),
          ),
        ],
      ),
      body: tracks.isEmpty
          ? const Center(child: Text('La cola está vacía.'))
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
              itemCount: tracks.length,
              onReorder: ref.read(audioPlaybackProvider).reorderQueue,
              itemBuilder: (context, index) {
                final track = tracks[index];
                final active = track.path == currentPath;
                return Card(
                  key: ValueKey(track.path),
                  color: active
                      ? const Color(0xFFFF1124).withValues(alpha: 0.16)
                      : null,
                  child: ListTile(
                    leading: SizedBox(
                      width: 48,
                      height: 48,
                      child: AudioArtwork(track: track),
                    ),
                    title: Text(track.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${track.artist} · ${track.durationLabel}'),
                    onTap: () =>
                        ref.read(audioPlaybackProvider).playQueueItem(index),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Quitar de la cola',
                          onPressed: () => ref
                              .read(audioPlaybackProvider)
                              .removeQueueItem(index),
                          icon: const Icon(Icons.close_rounded),
                        ),
                        const Icon(Icons.drag_handle_rounded),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _addTrack(BuildContext context, WidgetRef ref) async {
    final library = ref.read(libraryProvider).tracks;
    if (library.isEmpty) return;
    final selected = await showModalBottomSheet<LocalAudioTrack>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, controller) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Agregar a la cola',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            ),
            Expanded(
              child: ListView.builder(
                controller: controller,
                itemCount: library.length,
                itemBuilder: (context, index) {
                  final track = library[index];
                  return ListTile(
                    leading: SizedBox(
                      width: 44,
                      height: 44,
                      child: AudioArtwork(track: track),
                    ),
                    title: Text(track.title),
                    subtitle: Text(track.artist),
                    onTap: () => Navigator.of(context).pop(track),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await ref.read(audioPlaybackProvider).addToQueue(selected);
    }
  }

  Future<void> _saveAsPlaylist(
    BuildContext context,
    WidgetRef ref,
    List<LocalAudioTrack> tracks,
  ) async {
    final controller = TextEditingController(text: 'Cola guardada');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guardar cola como playlist'),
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
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    await ref
        .read(playlistsProvider.notifier)
        .createPlaylistWithTracks(name, tracks);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cola guardada como playlist.')),
    );
  }
}
