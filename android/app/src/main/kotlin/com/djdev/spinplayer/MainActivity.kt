package com.djdev.spinplayer

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingDeleteUri: Uri? = null
    private var pendingDeleteRequiresRetry = false
    private var voiceControl: VoiceControl? = null
    private var voiceResumed = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voiceControl?.dispose()
        voiceControl = VoiceControl(this, flutterEngine.dartExecutor.binaryMessenger).also {
            if (voiceResumed) it.onResume()
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.djdev.spinplayer/app_control"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "moveToBack" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.djdev.spinplayer/media_management"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "deleteAudioFile" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("invalid_path", "La ruta del archivo no es válida.", null)
                    } else {
                        deleteAudioFile(path, result)
                    }
                }
                "getAudioLocation" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("invalid_path", "La ruta del archivo no es válida.", null)
                    } else {
                        result.success(resolveAudioLocation(path))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        voiceResumed = true
        voiceControl?.onResume()
    }

    override fun onPause() {
        voiceResumed = false
        voiceControl?.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        voiceControl?.dispose()
        voiceControl = null
        super.onDestroy()
    }

    private fun deleteAudioFile(path: String, result: MethodChannel.Result) {
        if (pendingDeleteResult != null) {
            result.error("delete_in_progress", "Ya hay una eliminación en curso.", null)
            return
        }

        val uri = findAudioUri(path)
        if (uri == null) {
            try {
                val file = File(path)
                if (file.path.startsWith(cacheDir.path) || file.path.startsWith(filesDir.path)) {
                    result.error(
                        "original_not_found",
                        "No se pudo localizar el archivo original en la biblioteca multimedia.",
                        null
                    )
                } else if (!file.exists() || file.delete()) {
                    result.success(true)
                } else {
                    result.error("delete_failed", "Android no permitió eliminar el archivo.", null)
                }
            } catch (error: Exception) {
                result.error("delete_failed", error.message, null)
            }
            return
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val request = MediaStore.createDeleteRequest(contentResolver, listOf(uri))
                pendingDeleteResult = result
                pendingDeleteUri = uri
                pendingDeleteRequiresRetry = false
                startIntentSenderForResult(
                    request.intentSender,
                    DELETE_AUDIO_REQUEST,
                    null,
                    0,
                    0,
                    0
                )
            } else {
                result.success(contentResolver.delete(uri, null, null) > 0)
            }
        } catch (error: RecoverableSecurityException) {
            pendingDeleteResult = result
            pendingDeleteUri = uri
            pendingDeleteRequiresRetry = true
            startIntentSenderForResult(
                error.userAction.actionIntent.intentSender,
                DELETE_AUDIO_REQUEST,
                null,
                0,
                0,
                0
            )
        } catch (error: Exception) {
            result.error("delete_failed", error.message, null)
        }
    }

    private fun findAudioUri(path: String): Uri? {
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        querySingleAudio(
            collection,
            "${MediaStore.Audio.Media.DATA} = ?",
            arrayOf(path)
        )?.let { return it }

        val file = File(path)
        if (!file.exists()) return null
        return querySingleAudio(
            collection,
            "${MediaStore.Audio.Media.DISPLAY_NAME} = ? AND ${MediaStore.Audio.Media.SIZE} = ?",
            arrayOf(file.name, file.length().toString())
        )
    }

    private fun resolveAudioLocation(path: String): String {
        val uri = findAudioUri(path) ?: return path
        val projection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            arrayOf(
                MediaStore.Audio.Media.DATA,
                MediaStore.Audio.Media.RELATIVE_PATH,
                MediaStore.Audio.Media.DISPLAY_NAME
            )
        } else {
            arrayOf(MediaStore.Audio.Media.DATA)
        }
        return contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
            if (!cursor.moveToFirst()) return@use path
            val dataIndex = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
            if (dataIndex >= 0) {
                cursor.getString(dataIndex)?.takeIf { it.isNotBlank() }?.let {
                    return@use it
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val relativePath = cursor.getString(
                    cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.RELATIVE_PATH)
                )
                val displayName = cursor.getString(
                    cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                )
                "/storage/emulated/0/$relativePath$displayName"
            } else {
                path
            }
        } ?: path
    }

    private fun querySingleAudio(
        collection: Uri,
        selection: String,
        selectionArgs: Array<String>
    ): Uri? = contentResolver.query(
        collection,
        arrayOf(MediaStore.Audio.Media._ID),
        selection,
        selectionArgs,
        null
    )?.use { cursor ->
        if (!cursor.moveToFirst()) return@use null
        val id = cursor.getLong(cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID))
        if (cursor.moveToNext()) return@use null
        ContentUris.withAppendedId(collection, id)
    }

    @Deprecated("Required for the MediaStore delete confirmation result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != DELETE_AUDIO_REQUEST) return
        val result = pendingDeleteResult
        val uri = pendingDeleteUri
        if (resultCode != Activity.RESULT_OK) {
            result?.success(false)
        } else if (pendingDeleteRequiresRetry && uri != null) {
            try {
                result?.success(contentResolver.delete(uri, null, null) > 0)
            } catch (error: Exception) {
                result?.error("delete_failed", error.message, null)
            }
        } else {
            result?.success(true)
        }
        pendingDeleteResult = null
        pendingDeleteUri = null
        pendingDeleteRequiresRetry = false
    }

    companion object {
        private const val DELETE_AUDIO_REQUEST = 4107
    }
}
