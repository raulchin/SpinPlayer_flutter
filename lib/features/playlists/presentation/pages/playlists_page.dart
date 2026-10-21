import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/spin_snack_bar.dart';
import '../../../../core/ui/track_art.dart';
import '../../../library/presentation/widgets/audio_artwork.dart';
import '../../domain/entities/user_playlist.dart';
import '../providers/playlists_provider.dart';
import 'playlist_detail_page.dart';

class PlaylistsPage extends ConsumerWidget {
  const PlaylistsPage({super.key});

  static const _playlists = [];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPlaylists = ref.watch(playlistsProvider);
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
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: DjHeader()),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                  sliver: SliverList.list(
                    children: [
                      Text(
                        'Mis Playlists',
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  height: 1,
                                ),
                      ),
                      const SizedBox(height: 16),
                      const _SearchAndFilter(),
                      const SizedBox(height: 12),
                      for (final playlist in userPlaylists) ...[
                        _PlaylistTile(
                          item: _PlaylistItem(
                            playlist.name,
                            playlist.description,
                            '${playlist.tracks.length} canciones',
                            playlist.tracks.length,
                            TrackArtStyle.city,
                            playlist: playlist,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      for (final playlist in _playlists) ...[
                        _PlaylistTile(item: playlist),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              right: 18,
              bottom: 92,
              child: FilledButton.icon(
                onPressed: () => _showCreatePlaylistDialog(context, ref),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  backgroundColor: const Color(0xFFFF1124),
                  shadowColor: const Color(0xFFFF1124).withValues(alpha: 0.6),
                  elevation: 16,
                ),
                icon: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded,
                      color: Color(0xFFFF1124), size: 24),
                ),
                label: const Text('Nueva playlist',
                    style: TextStyle(fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog(
      BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => const _NewPlaylistDialog(),
    );

    if (name == null || name.trim().isEmpty || !context.mounted) return;

    final playlist =
        await ref.read(playlistsProvider.notifier).createPlaylist(name);
    if (!context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistDetailPage(initialPlaylist: playlist),
      ),
    );
  }
}

class _NewPlaylistDialog extends StatefulWidget {
  const _NewPlaylistDialog();

  @override
  State<_NewPlaylistDialog> createState() => _NewPlaylistDialogState();
}

class _NewPlaylistDialogState extends State<_NewPlaylistDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 34, vertical: 24),
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFF1124), width: 1.2),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF181A1D), Color(0xFF08090B)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF1124).withValues(alpha: 0.24),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded,
                      color: Colors.white.withValues(alpha: 0.62)),
                ),
              ),
              Text(
                'Nueva Playlist',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                'Ingresa el nombre de tu playlist',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.54)),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Nombre',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.72))),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Escribe el nombre...',
                  hintStyle:
                      TextStyle(color: Colors.white.withValues(alpha: 0.34)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFFFF1124)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide:
                        const BorderSide(color: Color(0xFFFF1124), width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08)),
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Crear'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }
}

class _SearchAndFilter extends StatelessWidget {
  const _SearchAndFilter();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              gradient: const LinearGradient(
                  colors: [Color(0xFF1B1E21), Color(0xFF121416)]),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded,
                    color: Colors.white.withValues(alpha: 0.64), size: 23),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Buscar playlists...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Colors.white.withValues(alpha: 0.58)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 52,
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            gradient: const LinearGradient(
                colors: [Color(0xFF202326), Color(0xFF121416)]),
          ),
          child: const Icon(Icons.tune_rounded, size: 23),
        ),
      ],
    );
  }
}

class _PlaylistTile extends ConsumerWidget {
  const _PlaylistTile({required this.item});

  final _PlaylistItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PlaylistDetailPage(initialPlaylist: item.asPlaylist),
          ),
        );
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF181B1E), Color(0xFF101315)],
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 62,
              height: 58,
              child: item.asPlaylist.tracks.isEmpty
                  ? TrackArt(style: item.style)
                  : AudioArtwork(track: item.asPlaylist.tracks.first),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          )),
                  const SizedBox(height: 3),
                  Text(item.tags,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.64))),
                  const SizedBox(height: 3),
                  Text(item.countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.64))),
                ],
              ),
            ),
            const Icon(Icons.music_note_rounded,
                color: Color(0xFFFF1124), size: 18),
            const SizedBox(width: 5),
            Text('${item.count}',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(color: Colors.white.withValues(alpha: 0.66))),
            const SizedBox(width: 2),
            PopupMenuButton<_PlaylistAction>(
              icon: const Icon(Icons.more_vert_rounded,
                  size: 22, color: Colors.white),
              color: const Color(0xFF181B1E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              onSelected: (action) async {
                if (action == _PlaylistAction.edit) {
                  await _showEditPlaylistDialog(context, ref, item.asPlaylist);
                  return;
                }
                if (action == _PlaylistAction.delete) {
                  await _confirmDelete(context, ref, item.asPlaylist);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _PlaylistAction.edit,
                  enabled: item.asPlaylist.isPersisted,
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_rounded,
                        color: item.asPlaylist.isPersisted
                            ? const Color(0xFFFF1124)
                            : Colors.white38,
                      ),
                      const SizedBox(width: 12),
                      Text(item.asPlaylist.isPersisted
                          ? 'Editar'
                          : 'Demo no editable'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: _PlaylistAction.delete,
                  enabled: item.asPlaylist.isPersisted,
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        color: item.asPlaylist.isPersisted
                            ? const Color(0xFFFF1124)
                            : Colors.white38,
                      ),
                      const SizedBox(width: 12),
                      Text(item.asPlaylist.isPersisted
                          ? 'Eliminar'
                          : 'Demo no eliminable'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, UserPlaylist playlist) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF111316),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFFF1124)),
        ),
        title: const Text('Eliminar playlist'),
        content: Text(
            '¿Quieres eliminar "${playlist.name}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !context.mounted) return;

    await ref.read(playlistsProvider.notifier).deletePlaylist(playlist.id);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      spinSnackBar(message: 'Playlist "${playlist.name}" eliminada.'),
    );
  }

  Future<void> _showEditPlaylistDialog(
      BuildContext context, WidgetRef ref, UserPlaylist playlist) async {
    final result = await showDialog<_PlaylistEditResult>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => _EditPlaylistDialog(playlist: playlist),
    );

    if (result == null || !context.mounted) return;

    await ref.read(playlistsProvider.notifier).updatePlaylist(
          playlist.id,
          result.name,
          result.description,
        );
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      spinSnackBar(message: 'Playlist "${result.name}" actualizada.'),
    );
  }
}

enum _PlaylistAction { edit, delete }

class _PlaylistEditResult {
  const _PlaylistEditResult(this.name, this.description);

  final String name;
  final String description;
}

class _EditPlaylistDialog extends StatefulWidget {
  const _EditPlaylistDialog({required this.playlist});

  final UserPlaylist playlist;

  @override
  State<_EditPlaylistDialog> createState() => _EditPlaylistDialogState();
}

class _EditPlaylistDialogState extends State<_EditPlaylistDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.playlist.name);
    _descriptionController =
        TextEditingController(text: widget.playlist.description);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: const Color(0xFF111316),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFFF1124)),
      ),
      title: const Text('Editar playlist'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Descripción'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(
      _PlaylistEditResult(name, _descriptionController.text.trim()),
    );
  }
}

class _PlaylistItem {
  const _PlaylistItem(
    this.title,
    this.tags,
    this.countLabel,
    this.count,
    this.style, {
    this.playlist,
  });

  final String title;
  final String tags;
  final String countLabel;
  final int count;
  final TrackArtStyle style;
  final UserPlaylist? playlist;

  UserPlaylist get asPlaylist =>
      playlist ??
      UserPlaylist(
        id: 'mock-$title',
        name: title,
        description: tags,
        isPersisted: false,
      );
}
