package com.runbeat.runbeat

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.provider.Settings
import android.view.KeyEvent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Điều khiển nhạc đang phát bởi app khác (Spotify, YouTube Music, Zing MP3...).
 *
 * - Phát/dừng/chuyển bài: gửi "phím media" giống tai nghe Bluetooth → không cần quyền.
 * - Tên bài, ca sĩ: đọc từ MediaSession của app nhạc → cần người dùng bật
 *   "Quyền truy cập thông báo" cho RunBeat (MusicListenerService).
 */
class MusicChannel(private val context: Context) {

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "runbeat/music").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "command" -> {
                        command(call.arguments as String)
                        result.success(true)
                    }
                    "nowPlaying" -> result.success(nowPlaying())
                    "hasAccess" -> result.success(hasNotificationAccess())
                    "openAccessSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("MUSIC_ERROR", e.message, null)
            }
        }
    }

    /** Đã bật quyền truy cập thông báo cho RunBeat chưa. */
    private fun hasNotificationAccess(): Boolean {
        val enabled = Settings.Secure.getString(
            context.contentResolver, "enabled_notification_listeners"
        ) ?: return false
        return enabled.contains(context.packageName)
    }

    /** MediaController của app nhạc đang hoạt động (ưu tiên app đang phát). */
    private fun activeController(): MediaController? {
        if (!hasNotificationAccess()) return null
        val manager =
            context.getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager
        val sessions = manager.getActiveSessions(
            ComponentName(context, MusicListenerService::class.java)
        )
        return sessions.firstOrNull { it.playbackState?.state == PlaybackState.STATE_PLAYING }
            ?: sessions.firstOrNull()
    }

    private fun command(action: String) {
        val controller = activeController()
        if (controller != null) {
            // Có quyền → điều khiển trực tiếp, chính xác hơn
            val controls = controller.transportControls
            when (action) {
                "play_pause" ->
                    if (controller.playbackState?.state == PlaybackState.STATE_PLAYING) {
                        controls.pause()
                    } else {
                        controls.play()
                    }
                "next" -> controls.skipToNext()
                "previous" -> controls.skipToPrevious()
            }
            return
        }
        // Không có quyền → gửi phím media cho app nhạc gần nhất
        val code = when (action) {
            "play_pause" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return
        }
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, code))
        audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, code))
    }

    /** Thông tin bài đang phát, hoặc null nếu không biết. */
    private fun nowPlaying(): Map<String, Any?>? {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val controller = activeController()
        if (controller == null) {
            // Không có quyền: chỉ biết có nhạc đang phát hay không
            return mapOf("playing" to audio.isMusicActive, "known" to false)
        }
        val meta = controller.metadata
        val appName = try {
            val pm = context.packageManager
            pm.getApplicationLabel(pm.getApplicationInfo(controller.packageName, 0)).toString()
        } catch (e: Exception) {
            controller.packageName
        }
        return mapOf(
            "known" to true,
            "title" to meta?.getString(MediaMetadata.METADATA_KEY_TITLE),
            "artist" to (meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)),
            "app" to appName,
            "playing" to (controller.playbackState?.state == PlaybackState.STATE_PLAYING),
        )
    }
}
