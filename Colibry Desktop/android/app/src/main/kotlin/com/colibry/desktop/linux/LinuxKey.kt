package com.colibry.desktop.linux

/** X11 keysyms shared by the RFB viewer and its on-screen keyboard. */
internal object LinuxKey {
    const val BACKSPACE = 0xff08
    const val TAB = 0xff09
    const val ENTER = 0xff0d
    const val ESCAPE = 0xff1b
    const val HOME = 0xff50
    const val LEFT = 0xff51
    const val UP = 0xff52
    const val RIGHT = 0xff53
    const val DOWN = 0xff54
    const val PAGE_UP = 0xff55
    const val PAGE_DOWN = 0xff56
    const val END = 0xff57
    const val INSERT = 0xff63
    const val DELETE = 0xffff
    const val F1 = 0xffbe

    enum class Modifier(val left: Int, val right: Int) {
        SHIFT(0xffe1, 0xffe2),
        CTRL(0xffe3, 0xffe4),
        ALT(0xffe9, 0xffea),
        SUPER(0xffeb, 0xffec),
    }

    fun fromCodePoint(point: Int): Int = when (point) {
        '\n'.code -> ENTER
        '\t'.code -> TAB
        in 0x20..0x7e, in 0xa0..0xff -> point
        in 0x100..0xd7ff, in 0xe000..0x10ffff -> 0x01000000 or point
        else -> 0
    }
}
