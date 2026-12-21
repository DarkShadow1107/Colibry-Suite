package com.colibry.watch.phone.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.colibry.watch.shared.SuiteTheme
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/** Slow, low-cost version of the suite's three-blob gradient background. */
@Composable
fun AmbientBackground(
    suite: SuiteTheme,
    reduceMotion: Boolean,
    modifier: Modifier = Modifier,
) {
    val phase = if (reduceMotion) {
        0f
    } else {
        val transition = rememberInfiniteTransition(label = "ambient")
        val value by transition.animateFloat(
            initialValue = 0f,
            targetValue = (2 * PI).toFloat(),
            animationSpec = infiniteRepeatable(tween(26_000, easing = LinearEasing)),
            label = "phase",
        )
        value
    }
    Canvas(modifier) {
        drawRect(Color(suite.background))
        if (suite.id == "nothing") {
            val step = 22f
            var y = 0f
            while (y < size.height) {
                var x = 0f
                while (x < size.width) {
                    drawCircle(Color.White.copy(alpha = 0.025f), radius = 1.6f, center = Offset(x, y))
                    x += step
                }
                y += step
            }
            return@Canvas
        }
        val w = size.width
        val h = size.height
        data class Blob(val color: Int, val x: Float, val y: Float, val radius: Float, val speed: Float, val offset: Float)
        val blobs = listOf(
            Blob(suite.primary, 0.18f, 0.16f, 0.62f, 1f, 0f),
            Blob(suite.tertiary, 0.86f, 0.72f, 0.58f, 0.8f, 2.1f),
            Blob(suite.secondary, 0.55f, 0.46f, 0.52f, 1.15f, 4.2f),
        )
        for (blob in blobs) {
            val cx = (blob.x + 0.06f * cos(phase * blob.speed + blob.offset)) * w
            val cy = (blob.y + 0.06f * sin(phase * blob.speed * 0.9f + blob.offset)) * h
            val radius = blob.radius * maxOf(w, h) * 0.9f
            val color = Color(blob.color)
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(color.copy(alpha = 0.34f), color.copy(alpha = 0.13f), Color.Transparent),
                    center = Offset(cx, cy),
                    radius = radius,
                ),
                radius = radius,
                center = Offset(cx, cy),
            )
        }
        drawRect(
            Brush.verticalGradient(
                listOf(Color.Transparent, Color.Black.copy(alpha = 0.35f), Color.Black.copy(alpha = 0.75f)),
            ),
        )
    }
}

@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    padding: PaddingValues = PaddingValues(18.dp),
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(
        modifier
            .clip(RoundedCornerShape(26.dp))
            .background(
                Brush.verticalGradient(
                    listOf(Color.White.copy(alpha = 0.10f), Color.White.copy(alpha = 0.035f)),
                ),
            )
            .border(1.dp, Color.White.copy(alpha = 0.10f), RoundedCornerShape(26.dp))
            .padding(padding),
        content = content,
    )
}

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(
        text.uppercase(),
        modifier = modifier,
        style = MaterialTheme.typography.labelSmall,
        color = Color.White.copy(alpha = 0.70f),
    )
}

@Composable
fun CapsuleChip(
    text: String,
    selected: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    val suite = LocalSuiteTheme.current
    val accent = Color(suite.secondary)
    Box(
        modifier
            .clip(CircleShape)
            .background(if (selected) accent.copy(alpha = 0.18f) else Color.White.copy(alpha = 0.05f))
            .border(1.dp, if (selected) accent.copy(alpha = 0.55f) else Color.White.copy(alpha = 0.09f), CircleShape)
            .clickable(onClick = onClick)
            .padding(horizontal = 15.dp, vertical = 9.dp),
    ) {
        Text(
            text,
            style = MaterialTheme.typography.labelMedium,
            color = if (selected) Color.White else Color.White.copy(alpha = 0.60f),
        )
    }
}

@Composable
fun PrimaryPill(
    text: String,
    modifier: Modifier = Modifier,
    icon: ImageVector? = null,
    enabled: Boolean = true,
    loading: Boolean = false,
    onClick: () -> Unit,
) {
    val suite = LocalSuiteTheme.current
    Button(
        onClick = onClick,
        enabled = enabled && !loading,
        modifier = modifier
            .fillMaxWidth()
            .height(56.dp),
        shape = RoundedCornerShape(19.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = Color(suite.primary),
            contentColor = Color(suite.onPrimary),
            disabledContainerColor = Color.White.copy(alpha = 0.08f),
            disabledContentColor = Color.White.copy(alpha = 0.65f),
        ),
    ) {
        if (loading) {
            CircularProgressIndicator(
                modifier = Modifier.size(20.dp),
                strokeWidth = 2.dp,
                color = Color(suite.onPrimary),
            )
        } else {
            if (icon != null) {
                Icon(icon, contentDescription = null, modifier = Modifier.size(19.dp))
                Spacer(Modifier.width(9.dp))
            }
            Text(text, style = MaterialTheme.typography.labelLarge)
        }
    }
}

@Composable
fun Dot(color: Color, size: Dp = 8.dp) {
    Box(Modifier.size(size).clip(CircleShape).background(color))
}

@Composable
fun ThemeSwatches(suite: SuiteTheme, size: Dp = 9.dp, spacing: Dp = 4.dp) {
    Row(horizontalArrangement = Arrangement.spacedBy(spacing)) {
        Dot(Color(suite.primary), size)
        Dot(Color(suite.secondary), size)
        Dot(Color(suite.tertiary), size)
    }
}

/** The Colibry hummingbird mark, drawn in the suite's accent gradient. */
@Composable
fun ColibryMark(size: Dp = 38.dp, modifier: Modifier = Modifier) {
    val suite = LocalSuiteTheme.current
    Canvas(modifier.size(size).semantics { contentDescription = "Watch" }) {
        val radius = this.size.minDimension / 2f
        val center = Offset(this.size.width / 2f, this.size.height / 2f)
        drawCircle(
            brush = Brush.sweepGradient(
                colors = listOf(Color(suite.primary), Color(suite.secondary), Color(suite.tertiary), Color(suite.primary)),
                center = center,
            ),
            radius = radius,
            center = center,
        )
        drawCircle(Color.Black.copy(alpha = 0.62f), radius = radius * 0.84f, center = center)
        val w = this.size.width
        val h = this.size.height
        val wing = Path().apply {
            moveTo(w * 0.24f, h * 0.57f)
            cubicTo(w * 0.38f, h * 0.30f, w * 0.62f, h * 0.25f, w * 0.78f, h * 0.40f)
            cubicTo(w * 0.62f, h * 0.39f, w * 0.52f, h * 0.46f, w * 0.45f, h * 0.60f)
            cubicTo(w * 0.39f, h * 0.70f, w * 0.30f, h * 0.67f, w * 0.24f, h * 0.57f)
            close()
        }
        drawPath(wing, SolidColor(Color.White))
        drawCircle(Color(suite.primary), radius = radius * 0.065f, center = Offset(w * 0.57f, h * 0.43f))
        drawCircle(Color.White.copy(alpha = 0.5f), radius = radius * 0.02f, center = Offset(w * 0.59f, h * 0.41f))
    }
}

@Composable
fun SheetGrabber(modifier: Modifier = Modifier) {
    Box(
        modifier
            .padding(top = 10.dp, bottom = 6.dp)
            .size(width = 38.dp, height = 4.dp)
            .clip(CircleShape)
            .background(Color.White.copy(alpha = 0.22f)),
    )
}

@Composable
fun EmptyHint(text: String, modifier: Modifier = Modifier) {
    Text(
        text,
        modifier = modifier.fillMaxWidth(),
        style = MaterialTheme.typography.bodySmall,
        color = Color.White.copy(alpha = 0.45f),
        textAlign = TextAlign.Center,
    )
}
