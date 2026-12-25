package com.murattarslan.kam

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var playbackCallback: AudioManager.AudioPlaybackCallback? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createChannels()
    }

    /** Bildirim kanalları; kimlikler sunucudaki push.ts ile aynı. */
    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(NotificationManager::class.java).createNotificationChannels(
            listOf(
                NotificationChannel(
                    "kam_cagri",
                    getString(R.string.channel_urgent),
                    NotificationManager.IMPORTANCE_HIGH,
                ),
                NotificationChannel(
                    "kam_haber",
                    getString(R.string.channel_news),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            ),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setUpAudio(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kam/push")
            .setMethodCallHandler { call, result ->
                if (call.method == "openSettings") {
                    openNotificationSettings()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * Başka bir uygulama müzik çalıyor mu (other_audio.dart). Android 8'den
     * öncesinde yalnız sorulunca bakılır; orada oyunun kendi sesi ayırt
     * edilemez, o yüzden oyun müziği çalmıyorken sorulmalı.
     */
    private fun setUpAudio(flutterEngine: FlutterEngine) {
        val audio = getSystemService(AudioManager::class.java)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kam/audio")
        channel.setMethodCallHandler { call, result ->
            if (call.method == "otherAudioPlaying") {
                result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        hasOtherAudio(audio.activePlaybackConfigurations)
                    } else {
                        audio.isMusicActive
                    },
                )
            } else {
                result.notImplemented()
            }
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val callback = object : AudioManager.AudioPlaybackCallback() {
            override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>) {
                channel.invokeMethod("otherAudio", hasOtherAudio(configs))
            }
        }
        audio.registerAudioPlaybackCallback(callback, Handler(Looper.getMainLooper()))
        playbackCallback = callback
    }

    /** Oyunun kendi sesleri USAGE_GAME ile çalar, burada sayılmaz. */
    @RequiresApi(Build.VERSION_CODES.O)
    private fun hasOtherAudio(configs: List<AudioPlaybackConfiguration>) = configs.any {
        when (it.audioAttributes.usage) {
            AudioAttributes.USAGE_MEDIA,
            AudioAttributes.USAGE_VOICE_COMMUNICATION,
            AudioAttributes.USAGE_NOTIFICATION_RINGTONE,
            -> true
            else -> false
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            playbackCallback?.let {
                getSystemService(AudioManager::class.java).unregisterAudioPlaybackCallback(it)
            }
        }
        playbackCallback = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
        }
        startActivity(intent)
    }
}
