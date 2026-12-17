package com.colibry.island.ui.screens

import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.unit.dp
import com.colibry.island.core.Lang
import com.colibry.island.core.tr
import com.colibry.island.data.CompactTrackInfo
import com.colibry.island.data.PlayerStyle
import com.colibry.island.data.VinylStyle
import com.colibry.island.data.matchesSettingsSearch
import com.colibry.island.ui.*

@Composable
fun SettingsSearchAction(open: (Screen) -> Unit) {
    IconButton(onClick = { open(Screen.SEARCH) }) {
        Icon(Icons.Rounded.Search, tr("Search settings"), tint = Ui.Primary)
    }
}

private data class SearchItem(val title: String, val section: String, val screen: Screen, val words: String)

@Composable
fun SearchScreen(query: String, onQuery: (String) -> Unit, onBack: () -> Unit, open: (Screen) -> Unit) {
    val keyboard = LocalSoftwareKeyboardController.current
    val items = remember(Lang.code) { searchCatalog() }
    val found = remember(query, items) { items.filter { matchesSettingsSearch(query, "${it.title} ${it.section} ${it.words}") } }
    Page(tr("Search settings"), onBack, preview = {
        OutlinedTextField(query, { onQuery(it.take(80)) }, modifier = Modifier.fillMaxWidth(), singleLine = true,
            label = { Text(tr("Name or feature")) },
            leadingIcon = { Icon(Icons.Rounded.Search, null) },
            trailingIcon = {
                if (query.isNotEmpty()) IconButton(onClick = { onQuery("") }) {
                    Icon(Icons.Rounded.Close, tr("Clear search"))
                }
            })
    }) {
        SettingsHint(tr("Tap a result to open its settings section."))
        if (found.isEmpty()) Text(tr("No results"), color = Ui.Sub, modifier = Modifier.padding(12.dp))
        else Group {
            found.forEachIndexed { index, item ->
                GroupItem(posOf(index, found.size), Icons.Rounded.Search, item.title, item.section,
                    color = Tile.Indigo, onClick = { keyboard?.hide(); open(item.screen) }) { Arrow() }
            }
        }
    }
}

private fun searchCatalog(): List<SearchItem> {
    val appearance = tr("Appearance")
    val features = tr("Features")
    return listOf(
        SearchItem(tr("Themes"), appearance, Screen.THEMES, "Colibry Midnight Aurora Emerald Abyss Solar Flare Cyberpunk Neon Nothing Phone"),
        SearchItem(tr("Position and size"), appearance, Screen.SIZE, "notch camera top offset position width height"),
        SearchItem(tr("Size and shape"), appearance, Screen.LOOK, "icons radius rounded corners card scale"),
        SearchItem(tr("Color and border"), appearance, Screen.COLORS, "fill outline opacity shadow gradient"),
        SearchItem(tr("Player style"), appearance, Screen.PLAYER_LOOK,
            PlayerStyle.entries.joinToString(" ") { it.title }),
        SearchItem(tr("Artwork"), appearance, Screen.PLAYER_LOOK,
            VinylStyle.entries.joinToString(" ") { it.title }),
        SearchItem(tr("Song in the capsule"), appearance, Screen.PLAYER_CAPSULE,
            (CompactTrackInfo.entries.map { it.title } + listOf(
                tr("Limit capsule width"),
                tr("Capsule width with song"),
            )).joinToString(" ")),
        SearchItem(tr("Player gradient"), appearance, Screen.PLAYER_LOOK, "touch artwork player background"),
        SearchItem(tr("Text color"), appearance, Screen.COLORS, "font text color capsule card brief"),
        SearchItem("Liquid Glass", appearance, Screen.COLORS, "glass reflections density material"),
        SearchItem(tr("Island font"), appearance, Screen.FONT, "font bold typeface text"),
        SearchItem(tr("Island expansion"), appearance, Screen.ANIM, "liquid expansion animation spring motion speed elasticity HyperOS"),
        SearchItem(tr("Cards below the status bar"), appearance, Screen.ANIM, "placement wide card"),
        SearchItem(tr("Effects"), appearance, Screen.EFFECTS, "blur fps frame rate battery glow equalizer"),
        SearchItem(tr("Dynamic cards"), features, Screen.CARDS, "music player call timer recorder navigation"),
        SearchItem(tr("Media apps"), features, Screen.CARDS, "apps filter playback"),
        SearchItem(tr("Network speed in idle capsule"), features, Screen.CARDS, "network speed traffic bandwidth"),
        SearchItem(tr("Notifications"), features, Screen.NOTIFICATIONS, "message reply duration repeat WhatsApp Telegram"),
        SearchItem(tr("Icon position"), features, Screen.NOTIFICATIONS, "avatar camera center right left"),
        SearchItem(tr("Compact count"), features, Screen.NOTIFICATIONS, "compact notification count icon"),
        SearchItem(tr("Silent notifications"), features, Screen.NOTIFICATIONS, "Snapchat Instagram messages minimized silent"),
        SearchItem(tr("Apps"), features, Screen.NOTIF_APPS, "applications notifications always never"),
        SearchItem(tr("Why it didn't show"), features, Screen.NOTIF_DIAG, "notification diagnosis missing"),
        SearchItem(tr("Events"), features, Screen.EVENTS, "wifi bluetooth VPN USB hotspot headphones case battery charging debugging"),
        SearchItem(tr("Event display"), features, Screen.EVENTS, "duration delay timeout"),
        SearchItem(tr("Behavior"), features, Screen.BEHAVIOR, "AOD landscape games lockscreen schedule visibility source"),
        SearchItem(tr("When no activities are active"), features, Screen.BEHAVIOR, "idle empty capsule clock battery"),
        SearchItem(tr("Auto-hide the idle island"), features, Screen.BEHAVIOR, "timer idle hide timeout camera"),
        SearchItem(tr("Second activity alongside"), features, Screen.BEHAVIOR, "bubble side left right"),
        SearchItem(tr("Hide while recording the screen"), features, Screen.BEHAVIOR, "screen recording capture hide"),
        SearchItem(tr("Dismiss notification"), features, Screen.GESTURES, "dismiss delete notification long press"),
        SearchItem(tr("Gestures"), features, Screen.GESTURES, "gesture swipe tap double haptics"),
        SearchItem(tr("Scroll to top"), features, Screen.GESTURES, "gesture scroll page list top"),
        SearchItem(tr("Lyrics"), features, Screen.LYRICS, "Spotify lyrics synchronization offset"),
        SearchItem(tr("System banners"), features, Screen.BANNERS, "heads up duplicate notifications"),
        SearchItem(tr("Extra controls"), features, Screen.EXTRAS, "steps clock shortcuts contacts volume brightness"),
        SearchItem(tr("Brief"), features, Screen.EXTRAS, "clock date steps pages"),
        SearchItem(tr("App icon"), tr("About"), Screen.LAUNCHER, "hide icon home screen launcher tile"),
        SearchItem(tr("Permissions"), features, Screen.PERMISSIONS, "accessibility restricted settings permission"),
        SearchItem(tr("Keep the island running"), features, Screen.KEEPALIVE, "background restart crash battery"),
        SearchItem(tr("Banks"), features, Screen.BANKS, "bank blocked accessibility"),
        SearchItem(tr("Payment diagnostics"), features, Screen.PAYDIAG, "NFC Belkart payment transfer"),
    )
}
