import 'package:share_plus/share_plus.dart';

import '../../features/player/presentation/providers/driving_mode_provider.dart';
import '../../features/playlists/domain/entities/local_audio_track.dart';

Future<void> shareAudioTrack(
  LocalAudioTrack track, {
  required DrivingModeState mode,
}) {
  ensureDrivingActionsAllowed(mode);
  return Share.shareXFiles(
    [XFile(track.path)],
    text: 'Escucha "${track.title}" en SpinPlayer',
    subject: track.title,
  );
}
