package com.practice.cello.cello_practice

// Run independently on the JVM with MidiDecoder.kt. No framework or keyboard needed.
fun main() {
    val decoder = MidiDecoder()
    fun send(vararg data: Int): List<Int> {
        val framed = byteArrayOf(-1, -1, *data.map { it.toByte() }.toByteArray(), -1)
        return decoder.feed(framed, 2, data.size).map { it.toInt() and 255 }
    }

    check(send(0x90, 60, 100, 64, 98, 67, 96) ==
        listOf(0x90, 60, 100, 0x90, 64, 98, 0x90, 67, 96))
    check(send(0x8F, 60, 0, 0x9F, 60, 0) == listOf(0x8F, 60, 0, 0x9F, 60, 0))
    check(send(0x9A, 61, 0xF8).isEmpty())
    check(send(0xFE, 33, 62, 0xF8, 34) == listOf(0x9A, 61, 33, 0x9A, 62, 34))
    check(send(0xB3, 64, 127, 1, 111, 64, 0, 121, 0, 123, 0) ==
        listOf(0xB3, 64, 127, 0xB3, 64, 0, 0xB3, 121, 0, 0xB3, 123, 0))
    check(send(0xE0, 60, 23, 0xC0, 90, 0xD0, 50, 0xA0, 60, 127).isEmpty())
    check(send(0x90, 0, 0xF0, 0x7D, 0xF8, 60, 7, 0xF7, 62, 70).isEmpty())
    check(send(0x90, 60, 0xF2, 0, 1, 34, 55).isEmpty())
    check(send(0x90, 60, 0xFF, 50, 55) == listOf(0xFF, 0, 0))
    check(send(0x90, 61, 0x81, 0, 127, 127, 0) == listOf(0x81, 0, 127, 0x81, 127, 0))
    check(send(62).isEmpty())
    decoder.clear()
    check(send(64, 0, 60, 127).isEmpty())

    // Reframe the same mixed event stream at every possible two-buffer split.
    val packet = intArrayOf(0x91, 60, 100, 0xF8, 63, 99, 0xB1, 64, 127, 0x81, 60, 0, 63, 0)
    val expected = send(*packet)
    for (i in 0..packet.size) {
        decoder.clear()
        check(send(*packet.copyOfRange(0, i)) + send(*packet.copyOfRange(i, packet.size)) == expected)
    }
    println("MIDI stream decoder OK")
}
