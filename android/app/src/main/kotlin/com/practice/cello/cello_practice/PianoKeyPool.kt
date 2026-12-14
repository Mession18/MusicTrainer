package com.practice.cello.cello_practice

import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.FileInputStream

/** Dedicated live monitor, independent from demo, metronome and recording. */
internal class PianoKeyPool(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "musictrainer/keys")
    private val streams = IntArray(8)
    private var cursor = 0
    private var owner: Int? = null
    private var pool: SoundPool? = null
    private val samples = mutableMapOf<Int, Int>()
    private var loading: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val session = call.argument<Int>("session")
        if (call.method == "prepare") {
            release()
            owner = session
            loading = result
            try {
                load(call)
            } catch (_: Exception) {
                release()
            }
            return
        }
        if (session == owner) {
            when (call.method) {
                "play" -> runCatching {
                    val sample = samples[call.argument<Int>("index")] ?: return@runCatching
                    val gain = call.argument<Double>("gain")!!.toFloat().coerceIn(0f, 1f)
                    val rate = call.argument<Double>("rate")!!.toFloat().coerceIn(.5f, 2f)
                    // Different rates can finish out of order. Never lose a
                    // still-playing stream ID when recycling a monitor slot.
                    if (streams[cursor] != 0) pool?.stop(streams[cursor])
                    streams[cursor] = pool?.play(sample, gain, gain, 1, 0, rate) ?: 0
                    cursor = (cursor + 1) % streams.size
                }
                "stop" -> stop()
                "release" -> release()
                else -> return result.notImplemented()
            }
        }
        result.success(null)
    }

    private fun load(call: MethodCall) {
        val path = requireNotNull(call.argument<String>("path"))
        val indices = requireNotNull(call.argument<List<Int>>("indices"))
        val size = requireNotNull(call.argument<Int>("size"))
        require(indices.size in 1..44 && size in 45..100000)
        val player = SoundPool.Builder()
            .setMaxStreams(streams.size)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .build()
        pool = player
        // The listener is installed on the main looper; it cannot run until
        // the synchronous enqueue loop below has returned.
        var remaining = indices.size
        player.setOnLoadCompleteListener { source, _, status ->
            if (pool === source && loading != null) {
                if (status != 0) {
                    release()
                } else if (--remaining == 0) {
                    loading?.success(true)
                    loading = null
                }
            }
        }
        FileInputStream(path).use { input ->
            for ((position, index) in indices.withIndex()) {
                val sound = player.load(input.fd, position.toLong() * size, size.toLong(), 1)
                check(sound > 0)
                samples[index] = sound
            }
        }
    }

    fun stop() {
        for (stream in streams) if (stream != 0) runCatching { pool?.stop(stream) }
        streams.fill(0)
        cursor = 0
    }

    private fun release() {
        stop()
        owner = null
        samples.clear()
        val old = pool
        pool = null
        runCatching { old?.release() }
        loading?.success(false)
        loading = null
    }

    fun dispose() {
        release()
        channel.setMethodCallHandler(null)
    }
}
