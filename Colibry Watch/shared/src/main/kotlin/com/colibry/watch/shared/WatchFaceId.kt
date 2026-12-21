package com.colibry.watch.shared

enum class FaceCategory(val label: String) {
    DATA("Health & data"),
    GAME("Games"),
    ANIMATED("Animated"),
    CLASSIC("Classic"),
    MINIMAL("Minimal"),
}

/** Keep the wire keys stable across visual changes and package upgrades. */
enum class WatchFaceId(
    val key: String,
    val title: String,
    val tagline: String,
    val category: FaceCategory,
    val animated: Boolean,
) {
    TETRIS(
        "tetris", "Paper Blocks",
        "Rotating clusters stack and clear rows on a paper dial.",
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
        "A printed dial with a ticking seconds hand.",
        FaceCategory.CLASSIC, true,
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
        "tetromino", "Neon Cascade",
        "A wide neon board with a continuous falling-block sequence.",
        FaceCategory.GAME, true,
    ),
    PULSE("pulse", "Pulse Trace", "Heart rate and steps with a waveform motif.", FaceCategory.DATA, false),
    STRIDE("stride", "Stride", "Steps, daily goal and a live progress bar.", FaceCategory.DATA, false),
    SUMMIT("summit", "Summit", "Steps and heart rate beneath a layered skyline.", FaceCategory.DATA, false),
    RELAY("relay", "Relay", "Heart rate and steps inside a segmented bezel.", FaceCategory.DATA, false),
    TEMPO("tempo", "Tempo", "Stacked time beside heart rate and steps.", FaceCategory.DATA, false),
    OXYGEN("oxygen", "Oxygen Lab", "VO₂ max, heart rate and steps.", FaceCategory.DATA, false),
    LANES("lanes", "Fast Lanes", "Steps, heart rate and battery in three lanes.", FaceCategory.DATA, false),
    TARGET("target", "Daily Target", "Steps and progress toward your daily goal.", FaceCategory.DATA, false),
    VITALS("vitals", "Vital Signs", "VO₂ max, battery, steps and heart rate.", FaceCategory.DATA, false),
    TRAIL("trail", "Trail Map", "Local time zone, date and daily steps.", FaceCategory.DATA, false),
    STUDIO("studio", "Studio", "Oversized clock, unread notifications and steps.", FaceCategory.DATA, false),
    CIRCUIT("circuit", "Circuit", "Power, unread notifications, heart rate and steps.", FaceCategory.DATA, false),
    ECLIPSE("eclipse", "Eclipse", "A slender crescent frames the time and date.", FaceCategory.MINIMAL, false),
    RIDGE("ridge", "Blue Hour", "Layered mountains below the time, date and local zone.", FaceCategory.CLASSIC, false),
    METRO("metro", "Metro", "Transit lines link steps, battery and date.", FaceCategory.DATA, false),
    VINYL("vinyl", "Vinyl", "Highlights sweep the record once per minute.", FaceCategory.ANIMATED, true);

    val hasVo2Slot: Boolean get() = this == OXYGEN || this == VITALS

    companion object {
        val all: List<WatchFaceId> = entries
        fun byKey(key: String?): WatchFaceId = entries.firstOrNull { it.key == key } ?: TETRIS
    }
}
