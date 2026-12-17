package com.colibry.island.ui.screens

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import com.colibry.island.core.tr
import com.colibry.island.data.SettingsRepo
import com.colibry.island.ui.Group
import com.colibry.island.ui.GroupToggle
import com.colibry.island.ui.Page
import com.colibry.island.ui.Pos
import com.colibry.island.ui.Tile

@Composable
fun LyricsScreen(onBack: () -> Unit) {
    val s by SettingsRepo.state.collectAsState()
    Page(tr("Lyrics"), onBack) {
        Group {
            GroupToggle(if (s.lyricsEnabled) Pos.First else Pos.Single, Icons.Rounded.LibraryMusic, tr("Lyrics"),
                tr("The current line in the expanded player fills with white as it's sung"),
                s.lyricsEnabled, color = Tile.Pink) { v -> SettingsRepo.update { copy(lyricsEnabled = v) } }
            if (s.lyricsEnabled) GroupToggle(Pos.Last, Icons.Rounded.LibraryMusic,
                tr("Scroll long lines"),
                tr("Keep long karaoke lyrics on one scrolling line"),
                s.lyricsScroll, color = Tile.Pink) { value -> SettingsRepo.update { copy(lyricsScroll = value) } }
        }
        SettingsHint(tr("Lyrics come only from the active player. Timed lyrics follow playback; plain lyrics can be scrolled."))
    }
}
