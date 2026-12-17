package com.colibry.island.ui.setup

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.DirectionsCar
import androidx.compose.material.icons.rounded.KeyboardVoice
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.Swipe
import androidx.compose.material.icons.rounded.WifiTethering
import androidx.compose.runtime.Composable
import com.colibry.island.core.tr
import com.colibry.island.data.IslandSettings
import com.colibry.island.data.SettingsRepo
import com.colibry.island.ui.Group
import com.colibry.island.ui.GroupToggle
import com.colibry.island.ui.Pos
import com.colibry.island.ui.SectionHeader
import com.colibry.island.ui.Tile

@Composable
internal fun SetupActivities(s: IslandSettings) {
    Group {
        GroupToggle(Pos.First, Icons.Rounded.MusicNote, tr("Music player"), null, s.cardMedia, color = Tile.Purple) {
            SettingsRepo.update { copy(cardMedia = it) }
        }
        GroupToggle(Pos.Middle, Icons.Rounded.Notifications, tr("Messages"), null, s.cardMessages, color = Tile.Blue) {
            SettingsRepo.update { copy(cardMessages = it) }
        }
        GroupToggle(Pos.Middle, Icons.Rounded.Bolt, tr("Charging"), null, s.cardCharging, color = Tile.Green) {
            SettingsRepo.update { copy(cardCharging = it) }
        }
        GroupToggle(Pos.Middle, Icons.Rounded.KeyboardVoice, tr("Recording"),
            tr("Screen and voice recording"), s.cardRecording, color = Tile.Red) {
            SettingsRepo.update { copy(cardRecording = it) }
        }
        GroupToggle(Pos.Middle, Icons.Rounded.DirectionsCar, tr("Taxi, navigation and delivery"),
            null, s.cardLive, color = Tile.Yellow) {
            SettingsRepo.update { copy(cardLive = it) }
        }
        GroupToggle(Pos.Last, Icons.Rounded.Swipe, tr("Swipe between activities"),
            tr("Swipe left or right to switch events"), s.swipeActivities, color = Tile.Teal) {
            SettingsRepo.update { copy(swipeActivities = it) }
        }
    }
    SectionHeader(tr("More options"))
    Group {
        GroupToggle(Pos.First, Icons.Rounded.Speed, tr("Network speed"),
            tr("In the expanded download card"), s.showNetworkRate, color = Tile.Indigo) {
            SettingsRepo.update { copy(showNetworkRate = it) }
        }
        GroupToggle(Pos.Last, Icons.Rounded.WifiTethering, tr("Hotspot"),
            null, s.evHotspot, color = Tile.Teal) {
            SettingsRepo.update { copy(evHotspot = it) }
        }
    }
}
