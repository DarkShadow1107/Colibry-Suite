package com.colibry.dots

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

@Composable internal fun RideBanner(phase: Phase, options: Options) {
    val field = remember { DotFlow() }
    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp))
        .background(Brush.linearGradient(listOf(Color(0xFF221C2F), Color(0xFF643B42), Color(0xFFCE6B32))))) {
        Canvas(Modifier.matchParentSize()) {
            val w = size.width
            val h = size.height
            val u = minOf(w / 360, h / 184)
            val cx = w - 80 * u
            val cy = h * .49f
            drawCircle(Color(0x20FFBF88), 114 * u, Offset(cx, cy))
            drawCircle(Brush.verticalGradient(listOf(Color(0xFFFFE5AA), Color(0xFFFF9C44)), cy - 71*u, cy + 40*u),
                53 * u, Offset(cx - 36*u, cy - 10*u))
            fun ridge(y: Float, color: Color) {
                drawPath(Path().apply {
                    moveTo(0f, h)
                    lineTo(0f, y + 22*u)
                    cubicTo(w*.4f, y + 33*u, w*.5f, y - 25*u, w*.77f, y)
                    quadraticTo(w*.9f, y + 7*u, w, y - 20*u)
                    lineTo(w, h)
                    close()
                }, color)
            }
            ridge(h*.65f, Color(0xFF9E5040))
            ridge(h*.75f, Color(0xFF583343))
            ridge(h*.85f, Color(0xFF322335))
            val corner = CornerRadius(14*u)
            val origin = Offset(cx - 38*u, cy - 68*u)
            val bounds = Size(76*u, 136*u)
            drawRoundRect(Color(0xFF171623), origin, bounds, corner)
            drawRoundRect(Color(0xFFFFCE96), origin, bounds, corner, style = Stroke(2*u))
            drawRoundRect(Color(0xFFA48077), Offset(cx - 9*u, cy - 61*u), Size(18*u, 3*u), CornerRadius(2*u))
            for (i in 0..5) {
                val length = if (i == 2 || i == 5) 19f else 32f
                drawRoundRect(Color(0xFF695961), Offset(cx - 16*u, cy + (-27 + i*10)*u),
                    Size(length*u, 3*u), CornerRadius(2*u))
            }
            for (group in 0 until options.groups) {
                val x = cx + (field.column(group, options.groups) - .5f) * 68f * u
                for (dot in 0 until options.dots) {
                    val y = cy + (field.row(group, options.groups, dot, options.dots) - .5f) * 108f * u
                    drawCircle(Color(0xFFFFD49D), 1.9f * u, Offset(x, y))
                }
            }
            drawRect(Brush.horizontalGradient(listOf(Color(0xD51D1727), Color.Transparent), endX = w*.7f))
        }
        Column(Modifier.widthIn(min = 1.dp).fillMaxWidth(.56f).heightIn(min = 184.dp).padding(20.dp),
            verticalArrangement = Arrangement.Center) {
            Row(Modifier.background(Color(0x55000000), CircleShape).padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(8.dp).background(if (phase == Phase.ACTIVE) Color(0xFF85EAB9) else Color(0xFFFFBC78), CircleShape))
                Spacer(Modifier.width(7.dp))
                Text(phase.title, color = Color.White, style = MaterialTheme.typography.labelLarge)
            }
            Spacer(Modifier.height(16.dp))
            Text("Motion cues",
                color = Color.White, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(4.dp))
            Text("${options.groups} groups · ${options.strength.title}",
                color = Color(0xFFFFDEB9), style = MaterialTheme.typography.bodyMedium)
        }
    }
}
