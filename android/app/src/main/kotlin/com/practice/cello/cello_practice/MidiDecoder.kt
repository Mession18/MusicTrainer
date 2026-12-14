package com.practice.cello.cello_practice

import java.io.ByteArrayOutputStream

/** A MIDI 1.0 byte stream may omit repeated status bytes and split a message
 * across callbacks. Forward only complete note and pedal/control triples. */
internal class MidiDecoder {
    private var status = 0
    private var first = -1

    fun clear() {
        status = 0
        first = -1
    }

    fun feed(bytes: ByteArray, offset: Int, count: Int): ByteArray {
        val out = ByteArrayOutputStream()
        for (i in offset until offset + count) {
            val value = bytes[i].toInt() and 255
            when {
                value == 0xFF -> {
                    clear()
                    out.write(0xFF)
                    out.write(0)
                    out.write(0)
                }
                // Timing clock and other real-time messages can interrupt
                // even a half-received message without clearing its status.
                value >= 0xF8 -> continue
                value >= 0x80 -> {
                    clear()
                    // Ignore system common, SysEx and all unneeded voices
                    // including their running-status data.
                    if (value in 0x80..0x9F || value in 0xB0..0xBF) status = value
                }
                status == 0 -> continue
                first == -1 -> first = value
                else -> {
                    if (status < 0xB0 || first == 64 || first == 120 ||
                        first == 121 || first >= 123
                    ) {
                        out.write(status)
                        out.write(first)
                        out.write(value)
                    }
                    first = -1
                }
            }
        }
        return out.toByteArray()
    }
}
