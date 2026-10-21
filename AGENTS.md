# AGENTS.md

Guía operativa y especificación técnica para trabajar en SpinPlayer. Este archivo aplica a todo el repositorio.

## 1. Resumen del producto

SpinPlayer (`dj_dev_spinplayer`) es un reproductor de audio local para Android con una interfaz orientada a DJs.

Funciones implementadas:

- Exploración de la biblioteca de audio del dispositivo.
- Reproducción local en primer y segundo plano.
- Controles multimedia y notificación persistente mediante `audio_service`.
- Playlists locales persistidas.
- Cola editable, reproducción aleatoria y repetición.
- Ecualizador Android con perfiles y tres rangos de frecuencia.
- Fundido entre pistas configurable.
- Lectura básica de ReplayGain desde archivos MP3.
- Favoritos, pistas recientes, conteos de reproducción y búsquedas recientes.
- Importación múltiple de MP3 desde el selector de archivos.
- Compartir audio y eliminar archivos del dispositivo con consentimiento de Android.
- Tema oscuro y claro, con identidad visual negra y roja.
- Modo conduccion manual persistido, con controles grandes y gestos de cambio de pista.
- Comandos de voz por sesion desde el microfono del modo conduccion, con reconocimiento y TTS nativos de Android.

La descripción de `pubspec.yaml` menciona análisis BPM, pero actualmente no existe un analizador BPM funcional. `SongEntity.bpm` es solo un campo disponible para una futura implementación.

## 2. Alcance y plataformas

- Plataforma mantenida: Android.
- No asumir soporte para iOS, web o escritorio; esas plataformas no existen en el repositorio.
- Package/namespace Android: `com.djdev.spinplayer`.
- `compileSdk`: 36.
- `targetSdk`: 36.
- `minSdk`: valor provisto por Flutter mediante `flutter.minSdkVersion`.
- Java y Kotlin JVM target: 17.
- Android Gradle Plugin: 8.11.1.
- Kotlin: 2.2.20.
- Dart declarado: `>=3.4.0 <4.0.0`.
- El proyecto no usa FVM ni fija una versión de Flutter dentro del repositorio.
- Versión actual de la aplicación: `0.5.1+6`.

La compilación release todavía usa la clave debug. No tratarla como una configuración lista para distribución en tiendas.

## 3. Dependencias principales

Audio:

- `audio_service`: servicio en segundo plano, notificación y controles multimedia.
- `just_audio`: reproducción, cola y efectos Android.
- `audio_waveforms`: dependencia declarada; el visualizador actual no usa audio real.
- `on_audio_query`: consulta de canciones y artwork en MediaStore.

Estado y persistencia:

- `flutter_riverpod`: gestión de estado.
- `isar` y `isar_flutter_libs`: base local de playlists y esquemas de canciones.
- `shared_preferences`: preferencias y estadísticas ligeras.

Archivos y plataforma:

- `file_picker`: importación de MP3.
- `path` y `path_provider`: rutas y almacenamiento administrado.
- `permission_handler`: permisos de audio, almacenamiento y notificaciones.
- `share_plus`: compartir pistas.

Desarrollo:

- `flutter_lints`.
- `build_runner` e `isar_generator`.
- `flutter_launcher_icons`.
- `riverpod_generator` está declarado, pero los providers actuales son manuales.

Antes de eliminar una dependencia aparentemente no usada, verificar plugins nativos, archivos generados y comportamiento de Android.

## 4. Estructura del repositorio

```text
lib/
├── app/
│   ├── spin_player_app.dart
│   └── theme_mode_provider.dart
├── core/
│   ├── audio/
│   │   ├── queue_reorder.dart
│   │   ├── replay_gain_reader.dart
│   │   └── spin_audio_handler.dart
│   ├── share/
│   └── ui/
├── features/
│   ├── library/
│   │   ├── data/models/
│   │   └── presentation/
│   ├── player/presentation/
│   │   ├── pages/
│   │   ├── providers/
│   │   └── widgets/
│   └── playlists/
│       ├── data/models/
│       ├── domain/entities/
│       └── presentation/
└── main.dart

android/app/src/main/
├── AndroidManifest.xml
└── kotlin/com/djdev/spinplayer/MainActivity.kt

test/
└── widget_test.dart
```

La organización es feature-first con capas parciales `data`, `domain` y `presentation`. No es Clean Architecture estricta: varios providers acceden directamente a Isar, MediaStore, archivos y preferencias. Mantener el patrón existente salvo que una tarea solicite una refactorización arquitectónica explícita.

## 5. Arranque y composición

Flujo de `lib/main.dart`:

1. Inicializa Flutter con `WidgetsFlutterBinding.ensureInitialized()`.
2. Inicializa `AudioService` mediante `initSpinAudioService()`.
3. Si la inicialización falla, crea un `SpinAudioHandler` directo como fallback.
4. Inyecta el handler sobrescribiendo `spinAudioHandlerProvider` en `ProviderScope`.
5. Inicia `SpinPlayerApp`.

`SpinPlayerApp` usa Material 3 y abre `SpinPlayerShell`. El shell mantiene cuatro pestañas lazy dentro de un `IndexedStack`:

1. Inicio.
2. Playlists.
3. Explorar biblioteca.
4. Ajustes.

La navegación secundaria utiliza `MaterialPageRoute`; no hay router declarativo, rutas nombradas ni deep links.

## 6. Gestión de estado

Providers principales:

- `spinAudioHandlerProvider`: inyección obligatoria del handler de audio.
- `audioPlaybackProvider`: `ChangeNotifierProvider` para playback, posición y cola.
- `libraryProvider`: `StateNotifierProvider` para biblioteca, favoritos y estadísticas.
- `playlistsProvider`: `StateNotifierProvider` para playlists Isar.
- `playerPreferencesProvider`: visualizador y fundido.
- `themeModeProvider`: modo de tema persistido.
- `drivingModeProvider`: carga, modo normal y modo conduccion manual persistido.

Reglas:

- Seguir usando Riverpod manual salvo decisión arquitectónica explícita.
- Usar `ref.watch(...select(...))` cuando un widget necesita solo una propiedad frecuente.
- Evitar observar posición o pista actual desde una página completa si puede observarse desde una fila o widget pequeño.
- No realizar consultas, ordenamientos globales, decodificación o I/O pesado dentro de `build`.
- Para tareas fire-and-forget legítimas, usar `unawaited`; no ocultar errores críticos.
- Comprobar `mounted` o `context.mounted` después de cada `await` antes de usar UI.

## 7. Motor de audio

Archivo central: `lib/core/audio/spin_audio_handler.dart`.

`SpinAudioHandler`:

- Extiende `BaseAudioHandler` con `QueueHandler` y `SeekHandler`.
- Usa un único `AudioPlayer` de `just_audio`.
- Usa `ConcatenatingAudioSource` con preparación lazy.
- Expone cola, pista activa, posición, duración y eventos de inicio de pista.
- Publica `MediaItem`, `PlaybackState` y controles de notificación.
- Integra `AndroidEqualizer`.
- Restaura la última pista si el archivo aún existe.
- Mantiene caches en memoria para ReplayGain y artwork.

Invariantes críticas:

- La identidad de una pista es `LocalAudioTrack.path`.
- No reconstruir la fuente con `setAudioSource` si la cola no cambió; buscar dentro de la cola existente.
- Las mutaciones de playlist activa deben actualizar `ConcatenatingAudioSource` incrementalmente cuando sea posible.
- Las operaciones que cambian fuente están serializadas para evitar carreras por toques rápidos.
- `queueId` debe ser estable y coherente. Las playlists usan su ID; biblioteca y listas inteligentes usan IDs descriptivos.
- Una playlist reproduce únicamente sus pistas. No agregar automáticamente pistas de otras playlists.
- Invalidar fundidos obsoletos al cambiar de fuente o pista.
- No bloquear el isolate UI con lectura de archivos, artwork o serializaciones grandes.

El ajuste llamado crossfade es un fundido secuencial de volumen sobre un solo reproductor, no un solapamiento real entre dos fuentes. Un crossfade real requeriría dos reproductores coordinados.

ReplayGain actual:

- Inspecciona hasta 256 KiB iniciales del archivo.
- Lee metadatos ID3 `TXXX`/`COMM` compatibles.
- Cachea resultados en memoria.
- Reduce volumen y nunca amplifica por encima de 1.0.

El balance L/R se representa en estado, pero `just_audio` no aplica paneo nativo en esta implementación.

## 8. Biblioteca multimedia

Archivos clave:

- `lib/features/library/presentation/providers/library_provider.dart`.
- `lib/features/library/presentation/pages/library_page.dart`.
- `lib/features/library/presentation/widgets/audio_artwork.dart`.

El escaneo:

1. Solicita permiso de audio.
2. Usa permiso de almacenamiento como fallback en Android antiguo.
3. Consulta MediaStore externo con `on_audio_query`.
4. Conserva canciones marcadas como música y con ruta no vacía.

Metadatos disponibles en `LocalAudioTrack`:

- Ruta.
- Título, artista, álbum y género.
- Año y número de pista.
- Duración.
- ID y URI de MediaStore.
- Carpeta.

La pantalla permite vistas por canciones, álbumes, artistas, géneros y carpetas. La pista activa debe permanecer resaltada incluso si está pausada. La observación de pista activa pertenece a cada tile para no reconstruir toda la biblioteca.

El artwork visible se consulta de forma asíncrona y usa una cache LRU estática. No eliminar límites de cache ni aumentar tamaños de imagen sin medir memoria y rasterización.

## 9. Playlists e importación

Archivos clave:

- `lib/features/playlists/presentation/providers/playlists_provider.dart`.
- `lib/features/playlists/presentation/pages/playlist_detail_page.dart`.
- `lib/features/playlists/data/models/playlist_entity.dart`.
- `lib/features/playlists/domain/entities/local_audio_track.dart`.
- `lib/features/playlists/domain/entities/user_playlist.dart`.

`PlaylistEntity` persiste:

- ID Isar.
- Nombre.
- Descripción.
- Lista ordenada de rutas.
- Fecha de creación.

La base Isar se llama `spin_player` y se guarda en el directorio de documentos de la aplicación.

Reglas de importación:

- El selector acepta únicamente MP3 y selección múltiple.
- `PlatformFile.path` puede ser una copia temporal en cache en Android.
- Nunca persistir una ruta bajo `cache/file_picker` como ubicación definitiva.
- Intentar usar una ruta MediaStore real solo si existe y es utilizable.
- Si no existe una ruta estable, copiar el archivo a `Documents/imported_audio/<id>/`.
- La copia se escribe primero como `.part` y luego se renombra.
- Las rutas temporales antiguas aún existentes se migran al iniciar.
- Las rutas ya eliminadas solo pueden reenlazarse si MediaStore ofrece una coincidencia inequívoca.
- No sustituir imports administrados por coincidencias de basename; podrían corresponder a otro archivo.

Al eliminar una pista:

- Eliminar de una playlist no debe borrar el archivo.
- Eliminar del dispositivo es permanente y debe pedir confirmación.
- Los imports administrados se borran mediante `File.delete`.
- Los archivos MediaStore se borran mediante el canal nativo y el consentimiento de Android.
- Después del borrado, retirar la pista de todas las playlists, biblioteca y cola activa.

## 10. Persistencia

Isar:

- `PlaylistEntity` está en uso.
- `SongEntity` tiene esquema generado, pero actualmente no es la fuente de verdad de la biblioteca.
- La biblioteca se obtiene desde MediaStore.

SharedPreferences almacena:

- Tema.
- Estilo de visualizador.
- Duración del fundido.
- Favoritos.
- Reproducciones recientes.
- Conteos de reproducción.
- Búsquedas recientes.
- Ruta, título y artista de la última pista.
- Modo conduccion manual (`driving_mode_enabled_v1`).

No cambiar claves existentes sin migración. No mover datos persistentes desde Documents hacia cache.

## 11. Android nativo

`MainActivity` debe heredar de `AudioServiceActivity` para la integración de audio en segundo plano.

Canales de plataforma:

```text
com.djdev.spinplayer/app_control
  moveToBack

com.djdev.spinplayer/media_management
  deleteAudioFile(path)
  getAudioLocation(path)

com.djdev.spinplayer/voice_control
  availability
  listen
  cancel
  speak(text)
  stopSpeaking
  adjustVolume(direction)
```

Los nombres de canales, métodos y argumentos deben coincidir exactamente entre Dart y Kotlin.

La eliminación MediaStore:

- Busca primero por ruta y luego por nombre + tamaño si la coincidencia es única.
- En Android 11 o superior usa `MediaStore.createDeleteRequest`.
- En versiones anteriores usa `ContentResolver.delete`.
- Solo admite una solicitud de eliminación pendiente.
- No reemplazar este flujo por borrado directo indiscriminado.

Permisos declarados:

- `READ_MEDIA_AUDIO`.
- `READ_EXTERNAL_STORAGE` hasta SDK 32.
- `POST_NOTIFICATIONS`.
- `FOREGROUND_SERVICE`.
- `FOREGROUND_SERVICE_MEDIA_PLAYBACK`.
- `WAKE_LOCK`.
- `RECORD_AUDIO` para sesiones de voz iniciadas por el usuario.
- `MODIFY_AUDIO_SETTINGS` para volumen multimedia del sistema.

No eliminar el servicio de `audio_service`, `MediaButtonReceiver` ni `foregroundServiceType="mediaPlayback"` sin validar reproducción en segundo plano, notificación y controles externos.

## 12. UI y diseño

- Material 3.
- Color de acento principal: `#FF1124`.
- Tema predeterminado: oscuro.
- Lenguaje visual: DJ, negro, rojo neón, paneles oscuros y bordes redondeados.
- Textos visibles: español.
- No hay sistema de localización.
- Tipografía declarada: Roboto, sin fuente empacada.
- El tema claro existe, pero algunos widgets todavía contienen colores oscuros hardcodeados.
- El escalado global de texto está limitado entre 0.85 y 1.0.
- Debe conservarse funcionamiento en móviles y pantallas anchas tipo radio de 1024x600.

Al modificar UI:

- Mantener la identidad visual existente.
- Validar tema oscuro y claro.
- Evitar listas internas no virtualizadas para cientos de pistas.
- Usar `SliverList.builder`, `ListView.builder` o equivalentes lazy.
- No decodificar artwork a resoluciones mucho mayores que su tamaño visible.
- No crear controllers dentro de `build`; crearlos y disponerlos en el estado.
- Resaltar pista activa por ruta, tanto reproduciendo como pausada.
- Mantener acciones destructivas claramente diferenciadas y confirmadas.

### Modo Conduccion

- Se activa desde Ajustes y no detecta velocidad, movimiento, GPS ni CANBUS.
- Mientras carga su preferencia o esta activo, `DrivingModeGate` oculta la navegacion normal y excluye su foco e interaccion. No recrear el handler de audio al cambiar de modo.
- La vista muestra transporte grande y progreso de solo lectura. Deslizar a la izquierda cambia a la siguiente pista y a la derecha a la anterior, con umbral de 64 px y una operacion de transporte pendiente como maximo desde esta vista.
- Se bloquean entradas de mutacion de playlists, importacion, borrado, compartir y edicion de cola/EQ. No bloquear migraciones, restauracion ni limpieza/sincronizacion de una operacion ya autorizada.
- Salir requiere confirmacion manual de vehiculo detenido. Atras no desactiva el modo. La confirmacion no acredita que el vehiculo este realmente detenido.
- El modo se restaura al reiniciar; no mostrar controles normales interactivos antes de leer la preferencia. Una lectura fallida mantiene el modo bloqueado.
- Un flujo externo ya abierto o un efecto enviado a Android no puede cancelarse retroactivamente. Revalidar la politica antes de nuevos efectos irreversibles tras un `await`.

### Comandos De Voz

- Alcance: APK instalada en una radio Android, no integracion completa de Android Auto proyectado ni Android Automotive OS.
- Tecnologia: `SpeechRecognizer`, `TextToSpeech` y `AudioManager` nativos mediante `VoiceControl.kt` y MethodChannel; parser local de comandos en Dart, sin LLM ni API de pago.
- Configurar permiso de microfono desde Ajustes con el vehiculo detenido. Durante conduccion no abrir solicitudes de microfono ni de lectura multimedia nuevas: usar permisos ya concedidos.
- Pulsar el microfono inicia una sesion de hasta 15 segundos en espanol. No reiniciar la escucha automaticamente ni prometer wakeword continuo: "Hola SpinPlayer" solo se interpreta dentro de una sesion abierta.
- `EXTRA_PREFER_OFFLINE` es solo una preferencia; la disponibilidad y privacidad de red dependen del servicio instalado en la radio. Se requiere una voz TTS en espanol para las respuestas.
- Play, pause, shuffle y repeticion son comandos explicitos e idempotentes. Playlist por nombre normalizado y coincidencia unica; no inferir generos ni mezclar colas de playlists.
- El volumen cambia un paso en `AudioManager.STREAM_MUSIC`, no el volumen de ReplayGain/fundidos de just_audio ni necesariamente el amplificador fisico de la radio.
- Cancelar cierra reconocimiento/TTS e invalida resultados tardios. Una operacion de transporte ya enviada al motor puede terminar; no se revierte una accion ya autorizada.
- Salir de conduccion o pasar a background cancela la voz. No mantener microfono abierto en segundo plano. La voz no puede borrar, importar, editar ni desactivar el bloqueo de conduccion.
- Android Auto no esta completo: faltan catalogo navegable y callbacks de busqueda/seleccion para el host. No anunciar soporte solo por disponer de MediaSession.

## 13. Convenciones de código

- Archivos Dart en `snake_case`.
- Tipos en `UpperCamelCase`.
- Miembros y variables en `lowerCamelCase`.
- Imports relativos para código interno y `package:` para dependencias.
- Preferir `const` cuando sea correcto.
- Mantener widgets privados cerca de la pantalla si no son reutilizables.
- Extraer componentes compartidos a `core/ui` o al directorio `widgets` de la feature.
- Usar código autoexplicativo; comentarios solo para decisiones no evidentes.
- Mantener null safety estricta.
- No usar `print`; para diagnóstico temporal usar `debugPrint` y retirar ruido innecesario.
- No capturar excepciones críticas sin registrar o representar el fallo.
- Evitar compatibilidad retroactiva sin un caso real de datos persistidos o API externa.
- Ejecutar `dart format` en archivos Dart modificados.

## 14. Archivos generados

No editar manualmente:

- `lib/features/library/data/models/song_entity.g.dart`.
- `lib/features/playlists/data/models/playlist_entity.g.dart`.
- Archivos de registro de plugins de Flutter.

Después de cambiar anotaciones o campos Isar:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Cambiar un esquema Isar también requiere evaluar migración y compatibilidad con datos instalados; regenerar código no es una migración por sí solo.

## 15. Comandos de desarrollo

Instalación:

```bash
flutter pub get
```

Ejecución:

```bash
flutter devices
flutter run -d <device-id>
```

Calidad:

```bash
dart format lib test
flutter analyze
flutter test
```

Generación:

```bash
dart run build_runner build --delete-conflicting-outputs
dart run flutter_launcher_icons
```

Build Android:

```bash
flutter build apk --debug
flutter build apk --release
```

El Gradle de la aplicación renombra APKs como `Dj-Dev-SpinPlayer-v<version>-<variant>.apk`. Flutter también puede informar la ruta estándar de salida según la tarea usada.

## 16. Validación mínima por tipo de cambio

Todo cambio Dart:

```bash
dart format <archivos-modificados>
flutter analyze
flutter test
```

Audio o cola:

- Reproducir una playlist grande.
- Cambiar rápidamente entre varias pistas.
- Verificar play/pause, seek, siguiente y anterior.
- Reordenar, agregar y eliminar mientras reproduce.
- Verificar shuffle y los tres modos de repetición.
- Probar fundido en 0 y en un valor mayor que 0.
- Probar background, notificación y botones multimedia.

Biblioteca y playlists:

- Conceder y denegar permisos.
- Escanear una biblioteca grande.
- Buscar y alternar agrupaciones.
- Confirmar resaltado de pista activa.
- Importar múltiples MP3.
- Reiniciar la aplicación.
- Borrar cache y verificar que imports administrados sigan reproduciéndose.
- Eliminar de playlist sin borrar el archivo.
- Eliminar del dispositivo aceptando y rechazando el diálogo Android.

Persistencia:

- Probar con datos existentes, no solo instalación limpia.
- Reiniciar el proceso después de cada escritura relevante.
- Verificar que rutas y orden de playlist se mantengan.

UI:

- Tema oscuro y claro.
- Teléfono angosto.
- Pantalla 1024x600.
- Texto largo y metadatos faltantes.
- Listas vacías y estados de error.

Android nativo o manifest:

```bash
flutter build apk --debug
```

## 17. Rendimiento y estabilidad

Prioridades del proyecto:

- La reproducción no debe interrumpirse por rebuilds o actualizaciones de playlist.
- Evitar `setAudioSource` repetido para una cola sin cambios.
- Evitar trabajo O(N²) en listas y búsquedas.
- Mantener listas virtualizadas.
- Limitar caches de artwork y metadatos.
- Evitar escrituras completas frecuentes de mapas grandes en el isolate UI.
- No hacer consultas MediaStore o I/O síncrono desde `build`.
- Serializar operaciones nativas o de fuente que puedan competir.
- Conservar la pista actual y su posición durante mutaciones de cola siempre que sea posible.

Para investigar jank usar Flutter DevTools en profile mode y medir, no optimizar a ciegas.

## 18. Versionado y release

- La versión fuente está en `pubspec.yaml`.
- `SettingsPage.appVersion` contiene una representación visible manual y debe mantenerse sincronizada.
- No incluir keystores, contraseñas ni secretos en Git.
- Configurar una firma release real antes de publicar.
- Cambios de package name requieren actualizar namespace, application ID, package Kotlin, manifest, canales y cualquier integración externa.
- Regenerar iconos puede sobrescribir recursos Android; revisar el diff antes de aceptarlo.

## 19. Trabajo seguro en el repositorio

- El árbol puede contener cambios del usuario o de otros agentes.
- Revisar `git status` y diffs antes de editar.
- No revertir, sobrescribir ni formatear masivamente archivos ajenos a la tarea.
- No usar `git reset --hard`, `git checkout --` ni comandos destructivos sin autorización explícita.
- No hacer commit, amend, push o crear PR salvo solicitud explícita.
- Mantener los cambios pequeños y enfocados.
- Si un archivo modificado contiene trabajo ajeno, integrar el cambio sin eliminarlo.

## 20. Limitaciones conocidas

- No existe análisis BPM funcional.
- El visualizador no usa waveform real.
- El fundido no es crossfade real con solapamiento.
- EQ, balance y ReplayGain tienen alcance limitado; balance no modifica canales.
- Algunas secciones de Inicio contienen contenido estático.
- Algunos controles visibles todavía son placeholders o no tienen acción.
- El tema claro no cubre todos los colores hardcodeados.
- `SongEntity` no es una cache activa de la biblioteca.
- La voz tiene pruebas del parser, controller y contrato MethodChannel con dobles; faltan pruebas del handler real, Isar y servicios Android de voz en un dispositivo.
- No hay pruebas de integración ni CI.
- El fallback de `AudioService` permite continuar, pero puede perder capacidades de segundo plano.
- No existe configuración de firma release para producción.

No presentar estas limitaciones como funciones terminadas. Si una tarea las aborda, añadir pruebas y actualizar este documento cuando cambie la arquitectura o el comportamiento contractual.
