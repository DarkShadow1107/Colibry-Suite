package com.colibry.health.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    padding: Dp = 16.dp,
    content: @Composable ColumnScope.() -> Unit,
) {
    val shape = RoundedCornerShape(22.dp)
    Column(
        modifier
            .fillMaxWidth()
            .shadow(10.dp, shape, clip = false)
            .clip(shape)
            .background(
                Brush.linearGradient(
                    listOf(
                        Color.White.copy(alpha = 0.10f),
                        Color.White.copy(alpha = 0.035f),
                    ),
                ),
            )
            .border(
                1.dp,
                Brush.linearGradient(
                    listOf(
                        Color.White.copy(alpha = 0.30f),
                        Color.White.copy(alpha = 0.05f),
                    ),
                ),
                shape,
            )
            .padding(padding),
        content = content,
    )
}

@Composable
fun SectionTitle(text: String, trailing: String? = null) {
    Row(
        Modifier.fillMaxWidth().padding(top = 6.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text.uppercase(),
            style = MaterialTheme.typography.labelSmall,
            color = HealthColors.TextSecondary,
            modifier = Modifier.weight(1f),
        )
        if (trailing != null) {
            Text(
                trailing,
                style = MaterialTheme.typography.labelSmall,
                color = HealthColors.TextMuted,
            )
        }
    }
}

/** A circular progress ring with arbitrary content in the middle. */
@Composable
fun MetricRing(
    progress: Float,
    color: Color,
    modifier: Modifier = Modifier.size(150.dp),
    strokeWidth: Dp = 12.dp,
    trackColor: Color = HealthColors.Track,
    gradient: List<Color>? = null,
    content: @Composable BoxScope.() -> Unit = {},
) {
    Box(modifier, contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            val stroke = strokeWidth.toPx()
            val arcSize = Size(size.width - stroke, size.height - stroke)
            val topLeft = Offset(stroke / 2, stroke / 2)
            drawArc(
                color = trackColor,
                startAngle = -90f,
                sweepAngle = 360f,
                useCenter = false,
                topLeft = topLeft,
                size = arcSize,
                style = Stroke(width = stroke, cap = StrokeCap.Round),
            )
            val sweep = 360f * progress.coerceIn(0f, 1f)
            if (sweep > 0f) {
                if (gradient != null && gradient.isNotEmpty()) {
                    drawArc(
                        brush = Brush.sweepGradient(gradient),
                        startAngle = -90f,
                        sweepAngle = sweep,
                        useCenter = false,
                        topLeft = topLeft,
                        size = arcSize,
                        style = Stroke(width = stroke, cap = StrokeCap.Round),
                    )
                } else {
                    drawArc(
                        color = color,
                        startAngle = -90f,
                        sweepAngle = sweep,
                        useCenter = false,
                        topLeft = topLeft,
                        size = arcSize,
                        style = Stroke(width = stroke, cap = StrokeCap.Round),
                    )
                }
            }
        }
        content()
    }
}

/** A compact bar chart with an optional goal line. */
@Composable
fun BarChart(
    values: List<Float>,
    color: Color,
    modifier: Modifier = Modifier,
    labels: List<String> = emptyList(),
    goal: Float? = null,
) {
    Column(modifier.fillMaxWidth()) {
        Canvas(Modifier.fillMaxWidth().height(130.dp)) {
            if (values.isEmpty()) return@Canvas
            val reserved = 6.dp.toPx()
            val usableHeight = size.height - reserved
            val maximum = maxOf(values.maxOrNull() ?: 0f, goal ?: 0f, 1f)
            val slot = size.width / values.size
            val barWidth = (slot * 0.56f).coerceAtMost(26.dp.toPx())
            values.forEachIndexed { index, value ->
                val height = (value / maximum) * usableHeight
                val left = index * slot + (slot - barWidth) / 2
                val isLast = index == values.lastIndex
                drawRoundRect(
                    color = if (isLast) color else color.copy(alpha = 0.45f),
                    topLeft = Offset(left, size.height - height),
                    size = Size(barWidth, height.coerceAtLeast(2.dp.toPx())),
                    cornerRadius = CornerRadius(barWidth / 2, barWidth / 2),
                )
            }
            if (goal != null && goal > 0f) {
                val y = size.height - (goal / maximum) * usableHeight
                drawLine(
                    color = Color(0x99FFFFFF),
                    start = Offset(0f, y),
                    end = Offset(size.width, y),
                    strokeWidth = 1.dp.toPx(),
                )
            }
        }
        if (labels.isNotEmpty()) {
            Row(Modifier.fillMaxWidth().padding(top = 4.dp)) {
                labels.forEach { label ->
                    Text(
                        label,
                        style = MaterialTheme.typography.bodySmall,
                        color = HealthColors.TextMuted,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }
    }
}

/** A simple line chart used for weight, heart rate and sleep trends. */
@Composable
fun Sparkline(
    values: List<Float>,
    color: Color,
    modifier: Modifier = Modifier,
) {
    Canvas(modifier.fillMaxWidth().height(110.dp)) {
        if (values.isEmpty()) return@Canvas
        val minimum = values.minOrNull() ?: 0f
        val maximum = values.maxOrNull() ?: 0f
        val span = (maximum - minimum).coerceAtLeast(0.001f)
        val stepX = if (values.size > 1) size.width / (values.size - 1) else 0f
        fun point(index: Int): Offset {
            val x = if (values.size > 1) index * stepX else size.width / 2
            val y = size.height - ((values[index] - minimum) / span) * (size.height - 12.dp.toPx()) - 6.dp.toPx()
            return Offset(x, y)
        }
        if (values.size == 1) {
            drawCircle(color, radius = 4.dp.toPx(), center = point(0))
            return@Canvas
        }
        val path = Path().apply {
            moveTo(point(0).x, point(0).y)
            for (index in 1 until values.size) {
                val target = point(index)
                lineTo(target.x, target.y)
            }
        }
        drawPath(
            path,
            color,
            style = Stroke(width = 2.2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
        )
        values.indices.forEach { index ->
            drawCircle(color, radius = 2.2.dp.toPx(), center = point(index))
        }
    }
}

@Composable
fun StatTile(
    icon: ImageVector,
    label: String,
    value: String,
    color: Color,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier
            .clip(RoundedCornerShape(16.dp))
            .background(HealthColors.Glass)
            .border(1.dp, HealthColors.Border, RoundedCornerShape(16.dp))
            .padding(horizontal = 12.dp, vertical = 10.dp),
    ) {
        Icon(icon, contentDescription = null, tint = color, modifier = Modifier.size(16.dp))
        Spacer(Modifier.height(6.dp))
        Text(value, style = MaterialTheme.typography.titleMedium, color = HealthColors.TextPrimary)
        Text(label, style = MaterialTheme.typography.bodySmall, color = HealthColors.TextMuted)
    }
}

@Composable
fun MetricRow(
    icon: ImageVector,
    label: String,
    value: String,
    color: Color = HealthColors.Green,
) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = color, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(10.dp))
        Text(label, style = MaterialTheme.typography.bodyMedium, color = HealthColors.TextSecondary)
        Spacer(Modifier.weight(1f))
        Text(
            value,
            style = MaterialTheme.typography.bodyMedium,
            color = HealthColors.TextPrimary,
            fontWeight = FontWeight.SemiBold,
        )
    }
}

@Composable
fun NumberField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
    decimal: Boolean = false,
) {
    OutlinedTextField(
        value = value,
        onValueChange = { raw ->
            onValueChange(
                raw.filter { it.isDigit() || (decimal && (it == '.' || it == ',')) }
                    .replace(',', '.')
                    .take(6),
            )
        },
        label = { Text(label) },
        singleLine = true,
        keyboardOptions = KeyboardOptions(
            keyboardType = if (decimal) KeyboardType.Decimal else KeyboardType.Number,
        ),
        colors = OutlinedTextFieldDefaults.colors(
            focusedTextColor = HealthColors.TextPrimary,
            unfocusedTextColor = HealthColors.TextPrimary,
            focusedBorderColor = HealthColors.Green,
            unfocusedBorderColor = HealthColors.Border,
            focusedLabelColor = HealthColors.Green,
            unfocusedLabelColor = HealthColors.TextMuted,
            cursorColor = HealthColors.Green,
        ),
        modifier = modifier,
    )
}

@Composable
fun TextInput(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
) {
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label) },
        singleLine = true,
        colors = OutlinedTextFieldDefaults.colors(
            focusedTextColor = HealthColors.TextPrimary,
            unfocusedTextColor = HealthColors.TextPrimary,
            focusedBorderColor = HealthColors.Green,
            unfocusedBorderColor = HealthColors.Border,
            focusedLabelColor = HealthColors.Green,
            unfocusedLabelColor = HealthColors.TextMuted,
            cursorColor = HealthColors.Green,
        ),
        modifier = modifier,
    )
}

@Composable
fun GoalStepper(
    label: String,
    value: Int,
    unit: String,
    step: Int,
    range: IntRange,
    onChange: (Int) -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(label, style = MaterialTheme.typography.bodyMedium, color = HealthColors.TextPrimary)
            Text(
                "$value $unit",
                style = MaterialTheme.typography.bodySmall,
                color = HealthColors.TextMuted,
            )
        }
        StepperButton("−") { onChange((value - step).coerceIn(range)) }
        Spacer(Modifier.width(14.dp))
        StepperButton("+") { onChange((value + step).coerceIn(range)) }
    }
}

@Composable
private fun StepperButton(label: String, onClick: () -> Unit) {
    Box(
        Modifier
            .size(34.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(HealthColors.Glass)
            .border(1.dp, HealthColors.Border, RoundedCornerShape(12.dp))
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label,
            style = MaterialTheme.typography.titleMedium,
            color = HealthColors.Green,
        )
    }
}

@Composable
fun ChoicePill(
    label: String,
    selected: Boolean,
    color: Color = HealthColors.Green,
    onClick: () -> Unit,
) {
    Box(
        Modifier
            .clip(RoundedCornerShape(50))
            .background(if (selected) color.copy(alpha = 0.18f) else HealthColors.Glass)
            .border(1.dp, if (selected) color else HealthColors.Border, RoundedCornerShape(50))
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 7.dp),
    ) {
        Text(
            label,
            style = MaterialTheme.typography.bodySmall,
            color = if (selected) color else HealthColors.TextSecondary,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
        )
    }
}

@Composable
fun EmptyHint(text: String) {
    Text(
        text,
        style = MaterialTheme.typography.bodySmall,
        color = HealthColors.TextMuted,
        modifier = Modifier.fillMaxWidth().padding(vertical = 14.dp),
        textAlign = TextAlign.Center,
    )
}

@Composable
fun ScreenHeader(title: String, subtitle: String? = null, onBack: (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Start,
    ) {
        if (onBack != null) {
            Box(
                Modifier
                    .size(36.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(HealthColors.Glass)
                    .border(1.dp, HealthColors.Border, RoundedCornerShape(12.dp))
                    .clickable(onClick = onBack),
                contentAlignment = Alignment.Center,
            ) {
                Text("‹", fontSize = 22.sp, color = HealthColors.TextPrimary)
            }
            Spacer(Modifier.width(12.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(
                title,
                style = MaterialTheme.typography.headlineMedium,
                color = HealthColors.TextPrimary,
            )
            if (subtitle != null) {
                Text(
                    subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = HealthColors.TextMuted,
                )
            }
        }
    }
}
