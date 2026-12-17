package com.colibry.watch.shared

enum class FaceCategory(val label: String) {
    GAME("Games"),
    ANIMATED("Animated"),
    CLASSIC("Classic"),
    MINIMAL("Minimal"),
}

/**
 * The watch face catalogue. Each entry is implemented by [FaceRenderer] on the
 * watch and previewed by the phone companion.
 */
enum class WatchFaceId(
    val key: String,
    val title: String,
    val tagline: String,
    val category: FaceCategory,
    val animated: Boolean,
) {
    TETRIS(
        "tetris", "Tetris 1989",
        "The falling-block classic, playing itself forever.",
        FaceCategory.GAME, true,
    ),
    FLIP(
        "flip", "Flip Clock",
        "Split-flap digits turning with every minute.",
        FaceCategory.CLASSIC, true,
    ),
    AURORA(
        "aurora", "Aurora Glass",
        "Slow ribbons of northern light behind the time.",
        FaceCategory.ANIMATED, true,
    ),
    ORBIT(
        "orbit", "Neon Orbit",
        "Satellites tracing rings around the hour.",
        FaceCategory.ANIMATED, true,
    ),
    ANALOG(
        "analog", "Heritage Analog",
        "Hairline hands and a warm, printed dial.",
        FaceCategory.CLASSIC, false,
    ),
    DIGITAL(
        "digital", "Quiet Digital",
        "Nothing but the time, the date and the light.",
        FaceCategory.MINIMAL, false,
    ),
    EQUALIZER(
        "equalizer", "Pulse Equalizer",
        "A ring of bars breathing with the beat.",
        FaceCategory.ANIMATED, true,
    ),
    STARFIELD(
        "starfield", "Starlight",
        "A warp field of drifting stars.",
        FaceCategory.ANIMATED, true,
    ),
    MATRIX(
        "matrix", "Neon Matrix",
        "Columns of glyphs raining behind the clock.",
        FaceCategory.GAME, true,
    ),
    TETROMINO(
        "tetromino", "Tetromino Rain",
        "Tetrominoes stacking into a quiet skyline.",
        FaceCategory.GAME, true,
    );

    companion object {
        val all: List<WatchFaceId> = entries
        fun byKey(key: String?): WatchFaceId = entries.firstOrNull { it.key == key } ?: TETRIS
    }
}
