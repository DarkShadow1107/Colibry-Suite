package com.colibry.island.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.colibry.island.core.tr
import com.colibry.island.data.SettingsRepo
import com.colibry.island.data.SuiteTheme
import com.colibry.island.data.withSuiteTheme
import com.colibry.island.island.PreviewScene
import com.colibry.island.ui.screens.SettingsPreview

@Composable
internal fun ThemesScreen(onBack: () -> Unit) {
    val settings by SettingsRepo.state.collectAsState()
    var expanded by rememberSaveable { mutableStateOf(false) }
    var scene by rememberSaveable { mutableStateOf(PreviewScene.MUSIC) }
    Page(tr("Themes"), onBack, preview = {
        SettingsPreview(card = expanded, scene = scene, onScene = { scene = it }, onCardChange = { expanded = it })
    }) {
        GroupToggle(Pos.Single, Icons.Rounded.Palette, tr("Match island colors"),
            tr("Apply the theme to the capsule, cards and controls."), settings.matchIslandColors, color = Ui.Primary) { enabled ->
            SettingsRepo.update {
                copy(matchIslandColors = enabled).withSuiteTheme(suiteTheme, enabled)
            }
        }
        Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            SuiteTheme.entries.forEach { theme ->
                val selected = theme == settings.suiteTheme
                val shape = RoundedCornerShape(20.dp)
                val accent = Color(theme.secondary)
                Row(
                    Modifier.fillMaxWidth().clip(shape).background(Color(theme.card))
                        .border(if (selected) 2.dp else 1.dp, if (selected) accent else Ui.CardBorder, shape)
                        .selectable(selected, role = Role.RadioButton) {
                            SettingsRepo.update { withSuiteTheme(theme, matchIslandColors) }
                        }.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(
                        Modifier.width(64.dp).height(32.dp).background(Color(theme.background), CircleShape)
                            .border(1.dp, Color(theme.primary), CircleShape).padding(horizontal = 10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(Modifier.size(9.dp).background(accent, CircleShape))
                        Box(Modifier.size(7.dp).background(Color(theme.tertiary), CircleShape))
                    }
                    Text(theme.label, color = Color.White, style = MaterialTheme.typography.titleMedium,
                        modifier = Modifier.weight(1f))
                    if (selected) Icon(Icons.Rounded.Check, null, tint = accent)
                }
            }
        }
    }
}
