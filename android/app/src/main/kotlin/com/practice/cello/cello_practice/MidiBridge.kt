package com.practice.cello.cello_practice

import android.content.Context
import android.media.midi.MidiDevice
import android.media.midi.MidiDeviceInfo
import android.media.midi.MidiManager
import android.media.midi.MidiOutputPort
import android.media.midi.MidiReceiver
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Receive a single system MIDI 1.0 output port. No Bluetooth/USB discovery,
 * playback or microphone permissions are involved. State changes run on main. */
internal class MidiBridge(context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "musictrainer/midi")
    private val manager by lazy { context.getSystemService(MidiManager::class.java) }
    private val main = Handler(Looper.getMainLooper())
    private var session: Int? = null
    private var selectedId: Int? = null
    private var device: MidiDevice? = null
    private var port: MidiOutputPort? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(::handle)
    }

    private val callback = object : MidiManager.DeviceCallback() {
        override fun onDeviceAdded(info: MidiDeviceInfo) = updatePorts()

        override fun onDeviceRemoved(info: MidiDeviceInfo) {
            if (info.id == selectedId) {
                interrupted("MIDI 键盘已移除，请重新连接。")
            }
            updatePorts()
        }
    }

    private fun updatePorts() {
        val owner = session ?: return
        val ports = runCatching { ports(manager ?: return) }.getOrNull() ?: return
        channel.invokeMethod("ports", mapOf("session" to owner, "ports" to ports))
    }

    @Suppress("DEPRECATION")
    private fun devices(service: MidiManager): List<MidiDeviceInfo> =
        if (Build.VERSION.SDK_INT >= 33) {
            service.getDevicesForTransport(MidiManager.TRANSPORT_MIDI_BYTE_STREAM).toList()
        } else {
            service.devices.toList()
        }

    private fun ports(service: MidiManager) = devices(service).flatMap { info ->
        val name = info.properties.getString(MidiDeviceInfo.PROPERTY_NAME)?.trim()
            ?.takeIf { it.isNotEmpty() } ?: "MIDI ${info.id}"
        info.ports.filter { it.type == MidiDeviceInfo.PortInfo.TYPE_OUTPUT }.map {
            mapOf(
                "id" to info.id,
                "port" to it.portNumber,
                "device" to name,
                "label" to it.name.orEmpty().trim(),
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun observe(service: MidiManager, owner: Int) {
        if (owner == session) return
        detach()
        if (Build.VERSION.SDK_INT >= 33) {
            service.registerDeviceCallback(
                MidiManager.TRANSPORT_MIDI_BYTE_STREAM, { main.post(it) }, callback
            )
        } else {
            service.registerDeviceCallback(callback, main)
        }
        session = owner
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val owner = call.argument<Int>("session")
        val service = manager
        if (service == null || owner == null) {
            result.error("unsupported", "此设备未提供系统 MIDI 服务。", null)
            return
        }
        if (call.method != "list" && session != owner) {
            result.error("expired", "键盘连接已结束。", null)
            return
        }
        try {
            when (call.method) {
                "list" -> {
                    observe(service, owner)
                    result.success(ports(service))
                }
                "open" -> {
                    release()
                    val id = call.argument<Int>("id")
                    val number = call.argument<Int>("port")
                    val info = devices(service).firstOrNull { it.id == id }
                    if (info == null || number == null || number !in 0 until info.outputPortCount) {
                        result.error("missing", "找不到此输出端口，请刷新后重试。", null)
                        return
                    }
                    selectedId = id
                    pending = result
                    service.openDevice(info, { opened ->
                        if (pending !== result) {
                            // The page closed, the request timed out, or the device
                            // vanished while the system was opening it.
                            runCatching { opened?.close() }
                        } else {
                            pending = null
                            device = opened
                            val output = runCatching { opened?.openOutputPort(number) }.getOrNull()
                            port = output
                            if (output == null || runCatching {
                                    output.connect(Receiver(output, owner))
                                }.isFailure
                            ) {
                                release()
                                result.error("unavailable", "无法连接键盘，请检查设备后重试。", null)
                            } else {
                                result.success(null)
                            }
                        }
                    }, main)
                }
                "close" -> {
                    release()
                    result.success(null)
                }
                "detach" -> {
                    detach()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            if (pending === result) pending = null
            if (call.method == "open") release()
            result.error("unavailable", "无法访问系统 MIDI 服务，请重试。", null)
        }
    }

    private inner class Receiver(
        val source: MidiOutputPort,
        val owner: Int,
    ) : MidiReceiver() {
        private val decoder = MidiDecoder()

        @Synchronized
        override fun onSend(msg: ByteArray, offset: Int, count: Int, timestamp: Long) {
            // Android owns msg. Only retain the freshly decoded event bytes.
            val events = decoder.feed(msg, offset, count)
            if (events.isNotEmpty()) emit(events, timestamp)
        }

        @Synchronized
        override fun onFlush() {
            decoder.clear()
            emit(byteArrayOf(-1, 0, 0), 0)
        }

        private fun emit(events: ByteArray, timestamp: Long) {
            val micros = (if (timestamp > 0) timestamp else System.nanoTime()) / 1000
            main.post {
                if (session == owner && port === source) {
                    channel.invokeMethod(
                        "keys", mapOf("session" to owner, "time" to micros, "events" to events)
                    )
                }
            }
        }
    }

    private fun release() {
        val oldPort = port
        port = null
        selectedId = null
        pending?.error("cancelled", "连接已取消。", null)
        pending = null
        runCatching { oldPort?.close() }
        runCatching { device?.close() }
        device = null
    }

    private fun interrupted(reason: String) {
        channel.invokeMethod("closed", mapOf("session" to session, "reason" to reason))
        release()
    }

    private fun detach() {
        release()
        if (session != null) runCatching { manager?.unregisterDeviceCallback(callback) }
        session = null
    }

    fun onStop() {
        if (selectedId != null) interrupted("应用已离开前台，重新连接即可继续。")
    }

    fun dispose() {
        detach()
        channel.setMethodCallHandler(null)
    }
}
