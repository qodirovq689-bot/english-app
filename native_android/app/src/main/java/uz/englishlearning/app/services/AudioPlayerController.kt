package uz.englishlearning.app.services

import android.content.Context
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Build

class AudioPlayerController(private val context: Context) {
    private var player: MediaPlayer? = null
    private var currentAsset: String? = null
    var currentSpeed: Float = 1.0f
        private set

    fun assetExists(assetPath: String): Boolean {
        return try {
            context.assets.openFd(assetPath).close()
            true
        } catch (_: Exception) {
            false
        }
    }

    fun isPlaying(assetPath: String? = null): Boolean {
        val p = player ?: return false
        return try {
            p.isPlaying && (assetPath == null || currentAsset == assetPath)
        } catch (_: Exception) {
            false
        }
    }

    fun playOrPause(
        assetPath: String,
        speed: Float = currentSpeed,
        onCompletion: (() -> Unit)? = null
    ): String? {
        currentSpeed = speed
        val existing = player
        if (existing != null && currentAsset == assetPath) {
            return try {
                if (existing.isPlaying) {
                    existing.pause()
                } else {
                    applySpeed(existing, speed)
                    existing.start()
                }
                null
            } catch (e: Exception) {
                "Audioni boshqarishda xatolik: ${e.message}"
            }
        }

        release()
        return try {
            val afd = context.assets.openFd(assetPath)
            val mp = MediaPlayer()
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            mp.prepare()
            applySpeed(mp, speed)
            mp.setOnCompletionListener { onCompletion?.invoke() }
            mp.start()
            player = mp
            currentAsset = assetPath
            null
        } catch (e: Exception) {
            "Audio fayl topilmadi yoki ochilmadi: $assetPath"
        }
    }

    fun replay(assetPath: String, speed: Float = currentSpeed, onCompletion: (() -> Unit)? = null): String? {
        val p = player
        if (p != null && currentAsset == assetPath) {
            return try {
                p.seekTo(0)
                applySpeed(p, speed)
                p.start()
                null
            } catch (e: Exception) {
                playOrPause(assetPath, speed, onCompletion)
            }
        }
        return playOrPause(assetPath, speed, onCompletion)
    }

    fun setSpeed(speed: Float) {
        currentSpeed = speed
        player?.let { applySpeed(it, speed) }
    }

    fun positionMs(): Int = try { player?.currentPosition ?: 0 } catch (_: Exception) { 0 }
    fun durationMs(): Int = try { player?.duration ?: 0 } catch (_: Exception) { 0 }

    private fun applySpeed(mp: MediaPlayer, speed: Float) {
        try {
            mp.playbackParams = PlaybackParams().setSpeed(speed)
        } catch (_: Exception) {
        }
    }

    fun release() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        currentAsset = null
    }
}
