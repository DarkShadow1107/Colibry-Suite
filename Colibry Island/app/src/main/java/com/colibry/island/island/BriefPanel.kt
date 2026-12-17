@file:OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)

package com.colibry.island.island

import android.text.format.DateFormat
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.colibry.island.core.AlarmInfo
import com.colibry.island.core.BatteryInfo
import com.colibry.island.core.IslandBus
import com.colibry.island.core.Lang
import com.colibry.island.core.Tints
import com.colibry.island.core.tr
import com.colibry.island.core.trf
import com.colibry.island.data.BriefClockStyle
import com.colibry.island.data.ExtraSettings
import com.colibry.island.data.IslandSettings
import com.colibry.island.service.StepRepo
import kotlinx.coroutines.launch
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Date

/** A bounded horizontal pager; the expanded island remains the only vertical scroll container. */
@Composable
internal fun BriefPanel(
    s: IslandSettings,
    extras: ExtraSettings,
    battery: BatteryInfo,
    now: Long,
    time: String,
    date: String,
    alarm: AlarmInfo?,
) {
    val locked by IslandBus.locked.collectAsState()
    val steps by StepRepo.count.collectAsState()
    val details = briefDetails(extras, locked, steps)
    val pageTitles = listOf(tr("Date and time"), tr("Steps today"))
    val pager = rememberPagerState(pageCount = { pageTitles.size })
    val scope = rememberCoroutineScope()
    fun turnPage(delta: Int) {
        scope.launch {
            val target = (pager.currentPage + delta).coerceIn(0, pageTitles.lastIndex)
            if (s.reduceEffects) pager.scrollToPage(target) else pager.animateScrollToPage(target)
        }
    }
    val pageDescription = trf("Page {0} of {1}: {2}", pager.currentPage + 1, pageTitles.size, pageTitles[pager.currentPage])
    // Pages wrap their content. A finite cross-axis cap also supports the outer vertical scroller.
    val maxPageHeight = (480f * LocalDensity.current.fontScale.coerceAtLeast(1f)).dp
    // Keep line height relative when FitText reduces a clock or grows the step count.
    ProvideTextStyle(LocalTextStyle.current.copy(lineHeight = 1.2.em)) {
        Column(Modifier.fillMaxWidth().testTag("brief-panel")) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                IconButton(
                    onClick = { turnPage(-1) },
                    enabled = pager.currentPage > 0,
                    modifier = Modifier.size(48.dp).testTag("brief-previous"),
                ) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, tr("Previous page"), tint = Color.White.copy(alpha = if (pager.currentPage > 0) 0.8f else 0.2f)) }
                Column(Modifier.weight(1f).semantics(mergeDescendants = true) { stateDescription = pageDescription }, horizontalAlignment = Alignment.CenterHorizontally) {
                    FitText(tr("Brief"), Color.White, 14.sp, 8.sp, FontWeight.SemiBold.island)
                    Row(Modifier.padding(top = 5.dp), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        repeat(pageTitles.size) { page ->
                            Box(Modifier.size(5.dp).clip(CircleShape)
                                .background(Color.White.copy(alpha = if (pager.currentPage == page) 0.9f else 0.25f)))
                        }
                    }
                }
                IconButton(
                    onClick = { turnPage(1) },
                    enabled = pager.currentPage < pageTitles.lastIndex,
                    modifier = Modifier.size(48.dp).testTag("brief-next"),
                ) { Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, tr("Next page"), tint = Color.White.copy(alpha = if (pager.currentPage < pageTitles.lastIndex) 0.8f else 0.2f)) }
            }
            HorizontalPager(
                state = pager,
                modifier = Modifier.fillMaxWidth().heightIn(max = maxPageHeight).testTag("brief-pages"),
                key = { it },
            ) { page ->
                Column(
                    Modifier.fillMaxWidth().padding(horizontal = 1.dp)
                        .clip(RoundedCornerShape(18.dp)).background(Color.White.copy(alpha = 0.06f))
                        .padding(8.dp).testTag("brief-page-$page"),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    FitText(pageTitles[page], Tints.Lavender, 13.sp, 9.sp, FontWeight.Medium.island, Modifier.fillMaxWidth())
                    when (page) {
                        0 -> BriefClockPage(s, extras.briefClockStyle, battery, now, time, date, alarm, locked)
                        1 -> BriefStepsPage(details)
                    }
                }
            }
        }
    }
}

@Composable
private fun ColumnScope.BriefClockPage(
    s: IslandSettings,
    style: BriefClockStyle,
    battery: BatteryInfo,
    now: Long,
    time: String,
    date: String,
    alarm: AlarmInfo?,
    locked: Boolean,
) {
    val context = LocalContext.current
    when (style) {
        BriefClockStyle.DIGITAL -> FitText(time, Color.White, 38.sp, 10.sp, FontWeight.Normal.island,
            Modifier.fillMaxWidth().testTag("brief-clock"), Digits)
        BriefClockStyle.SPLIT -> {
            val hour = SimpleDateFormat(if (DateFormat.is24HourFormat(context)) "HH" else "h", Lang.locale).format(Date(now))
            val minute = SimpleDateFormat("mm", Lang.locale).format(Date(now))
            Row(Modifier.fillMaxWidth().testTag("brief-clock").clearAndSetSemantics { contentDescription = time },
                horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                listOf(hour, minute).forEach { part ->
                    Box(Modifier.weight(1f).clip(RoundedCornerShape(10.dp)).background(Tints.Lavender.copy(alpha = 0.15f)).padding(6.dp), contentAlignment = Alignment.Center) {
                        FitText(part, Color.White, 32.sp, 10.sp, FontWeight.Medium.island, style = Digits)
                    }
                }
            }
            if (!DateFormat.is24HourFormat(context)) {
                FitText(SimpleDateFormat("a", Lang.locale).format(Date(now)), Tints.Lavender, 12.sp, 9.sp, FontWeight.Normal.island, Modifier.fillMaxWidth())
            }
        }
        BriefClockStyle.ANALOG -> {
            AnalogClock(now, Modifier.fillMaxWidth().height(64.dp))
            FitText(time, Color.White, 20.sp, 10.sp, FontWeight.Normal.island,
                Modifier.fillMaxWidth().testTag("brief-clock"), Digits)
        }
    }
    Text(date, color = Color.LightGray, fontSize = 13.sp, lineHeight = 17.sp,
        maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.fillMaxWidth())
    PinnedShortcutRow()
    if (battery.level >= 0) Row(Modifier.testTag("brief-battery"), verticalAlignment = Alignment.CenterVertically) {
        BatteryGlyph(battery.level, when {
            battery.charging -> Tints.Green
            battery.level <= 15 -> Tints.Red
            else -> Color.White
        }, Modifier.size(26.dp, 13.dp).testTag("expanded-brief-battery-icon"))
        Spacer(Modifier.width(6.dp))
        Text("${battery.level}%", color = Color.White, fontSize = 14.sp, style = Digits, maxLines = 1, softWrap = false)
    }
    alarm?.takeIf { it.triggerAt - now in 1..86_400_000L }?.let { next ->
        val alarmTime = wakeTime(context, next.triggerAt)
        val remaining = durationWords(next.triggerAt - now)
        val description = trf("{0} · in {1}", alarmTime, remaining)
        Row(Modifier.fillMaxWidth().testTag("brief-alarm")
            .then(if (!locked) Modifier.clickable { openAlarm(context, next) } else Modifier)
            .semantics(mergeDescendants = true) { contentDescription = description },
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Ios.alarm, null, tint = AlarmTint, modifier = Modifier.size(16.dp))
            Column(Modifier.weight(1f)) {
                FitText(alarmTime, AlarmTint, 14.sp, 9.sp, FontWeight.Medium.island, Modifier.fillMaxWidth(), Digits)
                FitText(remaining, AlarmTint.copy(alpha = 0.8f), 11.sp, 8.sp, FontWeight.Normal.island, Modifier.fillMaxWidth())
            }
        }
    }
}

@Composable
private fun ColumnScope.BriefStepsPage(details: BriefDetails) {
    when (details.stepsStatus) {
        BriefDataStatus.HIDDEN -> BriefMessage(tr("Unlock your phone to view"))
        BriefDataStatus.DISABLED -> BriefMessage(tr("Enable the step counter in Extra controls"))
        BriefDataStatus.UNAVAILABLE -> BriefMessage(tr("Waiting for step sensor data"))
        BriefDataStatus.READY -> {
            FitText(NumberFormat.getIntegerInstance(Lang.locale).format(details.steps), Color.White, 44.sp, 12.sp,
                FontWeight.Medium.island, Modifier.fillMaxWidth().testTag("brief-step-count"), Digits)
            Text(tr("Daily steps since enabling"), color = Color.LightGray,
                fontSize = 13.sp, lineHeight = 18.sp, maxLines = 3, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Composable
private fun ColumnScope.BriefMessage(message: String) {
    Box(Modifier.fillMaxWidth().padding(vertical = 8.dp), contentAlignment = Alignment.CenterStart) {
        Text(message, color = Color.LightGray, fontSize = 14.sp, lineHeight = 20.sp,
            maxLines = 6, overflow = TextOverflow.Ellipsis)
    }
}
