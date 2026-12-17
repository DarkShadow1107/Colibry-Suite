package com.colibry.island.ui.setup

import com.colibry.island.data.IslandMaterial
import com.colibry.island.data.withCalibrationHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Height
import androidx.compose.material.icons.rounded.Straighten
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.colibry.island.core.tr
import com.colibry.island.data.IslandSettings
import com.colibry.island.data.NewFeature
import com.colibry.island.data.SettingsRepo
import com.colibry.island.ui.Group
import com.colibry.island.ui.GroupStepSlider
import com.colibry.island.ui.Pos
import com.colibry.island.ui.SectionHeader
import com.colibry.island.ui.Tile
import com.colibry.island.ui.screens.ChoiceStrip
import com.colibry.island.ui.screens.Swatches

@Composable
internal fun MaterialPicker(s: IslandSettings) {
    SectionHeader(tr("Island material"))
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        IslandMaterial.entries.forEachIndexed { index, material ->
            SegmentedButton(
                selected = s.material == material,
                onClick = { SettingsRepo.update { withMaterial(material) } },
                shape = SegmentedButtonDefaults.itemShape(index, count = IslandMaterial.entries.size),
                label = { Text(when (material) {
                    IslandMaterial.PLAIN -> tr("Solid")
                    IslandMaterial.FROSTED -> tr("Frosted")
                    IslandMaterial.GLASS -> tr("Glass")
                }) },
            )
        }
    }
}

@Composable
internal fun CapsuleSizeControls(s: IslandSettings) {
    Group {
        GroupStepSlider(Pos.First, Icons.Rounded.Straighten, tr("Capsule width"),
            s.fineWidth ?: s.width * 10, 500..4000, color = Tile.Purple, newFeature = NewFeature.FINE_SIZE) { value ->
            SettingsRepo.update { copy(width = value / 10, fineWidth = value) }
        }
        GroupStepSlider(Pos.Last, Icons.Rounded.Height, tr("Capsule height"),
            s.fineHeight ?: s.height * 10, 180..900, color = Tile.Pink, newFeature = NewFeature.FINE_SIZE) { value ->
            SettingsRepo.update { withCalibrationHeight(value) }
        }
    }
}

@Composable
internal fun SetupStyleDetails(s: IslandSettings) {
    SectionHeader(tr("Shape"))
    ChoiceStrip(listOf(true, false), s.cornerRadius < 0, { round ->
        if (round) tr("Capsule") else tr("Rounded rectangle")
    }) { round -> SettingsRepo.update { copy(cornerRadius = if (round) -1 else (height / 3).coerceAtLeast(4)) } }
    SectionHeader(tr("Capsule color"))
    Swatches(listOf(0xFF000000, 0xFF302451, 0xFF163B35, 0xFF4A3020), s.color) { color ->
        SettingsRepo.update { copy(color = color) }
    }
}
