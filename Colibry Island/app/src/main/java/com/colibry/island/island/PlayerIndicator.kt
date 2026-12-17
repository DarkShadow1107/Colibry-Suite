package com.colibry.island.island

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.colibry.island.core.IslandBus
import com.colibry.island.core.MediaInfo
import com.colibry.island.core.tr
import com.colibry.island.data.IslandSettings

@Composable
internal fun PlayerIndicator(
    media: MediaInfo,
    s: IslandSettings,
    modifier: Modifier,
    accent: Color = media.accent,
) {
    val egg by IslandBus.egg.collectAsState()
    val label = when {
        media.loading -> tr("Buffering")
        media.playing -> tr("Playing")
        else -> tr("Paused")
    }
    val tint = remember(accent) { equalizerTint(accent) }
    Box(modifier.semantics { contentDescription = label }, contentAlignment = Alignment.Center) {
        when {
            egg && !media.loading -> SoulHeart(Modifier.fillMaxHeight().aspectRatio(1f))
            media.loading -> ProgressRing(null, tint, Modifier.size(14.dp), stroke = 1.7.dp, animate = !s.reduceEffects)
            media.playing -> Equalizer(accent, true, s.liveEqualizer, Modifier.fillMaxSize(), media = media)
            else -> Icon(Ios.pause, null, tint = tint, modifier = Modifier.size(13.dp))
        }
    }
}
