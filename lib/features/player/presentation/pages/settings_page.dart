import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme_mode_provider.dart';
import '../../../../core/ui/dj_header.dart';
import '../../../../core/ui/spin_snack_bar.dart';
import '../providers/driving_mode_provider.dart';
import '../providers/player_preferences_provider.dart';
import '../providers/voice_control_provider.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  static const appVersion = '0.5.1 (6)';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final colors = Theme.of(context).colorScheme;
    final playerPreferences = ref.watch(playerPreferencesProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: DjHeader()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 110),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Ajustes',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Apariencia',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Elige el tema visual de SpinPlayer.',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_rounded),
                                label: Text('Actual'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_rounded),
                                label: Text('Claro'),
                              ),
                            ],
                            selected: {themeMode},
                            onSelectionChanged: (selection) => ref
                                .read(themeModeProvider.notifier)
                                .setMode(selection.first),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Comandos de voz',
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          const Text(
                            'Configura el microfono con el vehiculo detenido. '
                            'En modo conduccion, pulsa el microfono y di un comando. '
                            'No hay escucha permanente. El reconocimiento puede '
                            'necesitar Internet y un servicio de voz instalado. '
                            'Las respuestas necesitan una voz TTS en espanol.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () async {
                              final voice =
                                  ref.read(voiceControlProvider.notifier);
                              await voice.configure();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                spinSnackBar(
                                  message:
                                      ref.read(voiceControlProvider).message,
                                  isError:
                                      ref.read(voiceControlProvider).phase ==
                                          VoicePhase.error,
                                ),
                              );
                            },
                            icon: const Icon(Icons.mic_rounded),
                            label: const Text('Configurar microfono'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Modo conduccion',
                              style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          const Text(
                            'Controles grandes y gestos: desliza a la izquierda '
                            'para la siguiente pista o a la derecha para la anterior. '
                            'Bloquea edicion, borrado, busqueda y compartir '
                            'hasta que confirmes que estas detenido. '
                            'Activacion manual, sin deteccion de movimiento.',
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () async {
                              FocusManager.instance.primaryFocus?.unfocus();
                              try {
                                await ref
                                    .read(drivingModeProvider.notifier)
                                    .enable();
                              } catch (_) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  spinSnackBar(
                                    message:
                                        'No se pudo activar el modo conduccion.',
                                    isError: true,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.drive_eta_rounded),
                            label: const Text('Activar modo conduccion'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reproducción y visualizador',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<VisualizerStyle>(
                            initialValue: playerPreferences.visualizerStyle,
                            decoration: const InputDecoration(
                              labelText: 'Visualizador',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: VisualizerStyle.bars,
                                child: Text('Barras'),
                              ),
                              DropdownMenuItem(
                                value: VisualizerStyle.pulse,
                                child: Text('Pulso'),
                              ),
                              DropdownMenuItem(
                                value: VisualizerStyle.off,
                                child: Text('Desactivado'),
                              ),
                            ],
                            onChanged: (style) {
                              if (style != null) {
                                ref
                                    .read(playerPreferencesProvider.notifier)
                                    .setVisualizerStyle(style);
                              }
                            },
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Crossfade: ${playerPreferences.crossfadeSeconds} s',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Slider(
                            value:
                                playerPreferences.crossfadeSeconds.toDouble(),
                            min: 0,
                            max: 8,
                            divisions: 8,
                            label:
                                '${playerPreferences.crossfadeSeconds} segundos',
                            onChanged: (value) => ref
                                .read(playerPreferencesProvider.notifier)
                                .setCrossfadeSeconds(value.round()),
                          ),
                          Text(
                            playerPreferences.crossfadeSeconds == 0
                                ? 'Reproducción gapless sin fundido.'
                                : 'Fundido suave al cambiar de pista.',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Acerca de',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 16),
                          const ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.album_rounded),
                            title: Text('SpinPlayer'),
                            subtitle: Text('Versión $appVersion'),
                          ),
                          const Divider(),
                          const ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.code_rounded),
                            title: Text('Realizado por Dj Dev'),
                            subtitle: Text('Todos los derechos reservados.'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
