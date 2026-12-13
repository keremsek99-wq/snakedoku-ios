package com.keremsekerci.purl.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

fun hex(value: Long): Color = Color(0xFF000000 or value)

object PurlColors {
    val paper = hex(0xF7F1E6)
    val card = hex(0xFFFBF4)
    val linen = hex(0xEFE4D2)
    val linenDeep = hex(0xE9DCC6)
    val grid = hex(0xE2D3BA)
    val hole = hex(0xC9B796)
    val dash = hex(0xCDBB9C)
    val ink = hex(0x2B2420)
    val quiet = hex(0x6E5F50)
    val yarn = hex(0xC8553D)
    val yarnDark = hex(0x9C3E2B)
    val yarnLight = hex(0xE58A6E)
    val blush = hex(0xF6E3D6)
    val button = hex(0xD9A441)
    val buttonDark = hex(0xA87A22)
    val buttonText = hex(0x3A2A12)
    val sewn = hex(0x2F4B7C)
    val sewnDark = hex(0x1E3256)
    val seam = hex(0x2F4B7C)
    val sage = hex(0x7E9F7A)
    val wood = hex(0x8C5A3C)
    val thread = hex(0xFFF8EC)
    val rose = hex(0xD98C8C)
    val kitten = hex(0xD9995A)
    val skin = hex(0xE8B996)
}

@Composable
fun PrimaryButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        modifier
            .fillMaxWidth()
            .height(64.dp)
            .clip(RoundedCornerShape(20.dp))
            .background(if (enabled) PurlColors.yarn else PurlColors.dash)
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, color = Color.White, fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.ExtraBold, fontSize = 20.sp, maxLines = 1)
    }
}

@Composable
fun SecondaryButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier
            .fillMaxWidth()
            .height(52.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(PurlColors.card)
            .border(2.dp, PurlColors.grid, RoundedCornerShape(16.dp))
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, color = PurlColors.ink, fontWeight = FontWeight.Bold, fontSize = 16.sp, textAlign = TextAlign.Center, maxLines = 2)
    }
}

@Composable
fun RoundIconButton(label: String, badge: String? = null, enabled: Boolean = true, onClick: () -> Unit) {
    Box(contentAlignment = Alignment.Center) {
        Box(
            Modifier
                .height(64.dp)
                .clip(CircleShape)
                .background(PurlColors.card)
                .border(2.dp, PurlColors.grid, CircleShape)
                .clickable(enabled = enabled, onClick = onClick)
                .padding(PaddingValues(horizontal = 18.dp)),
            contentAlignment = Alignment.Center,
        ) {
            Text(label, color = PurlColors.ink.copy(alpha = if (enabled) 1f else 0.4f), fontWeight = FontWeight.Bold, fontSize = 14.sp)
        }
        if (badge != null) {
            Text(
                badge,
                color = Color.White,
                fontSize = 12.sp,
                fontWeight = FontWeight.ExtraBold,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .clip(CircleShape)
                    .background(PurlColors.sewn)
                    .padding(horizontal = 6.dp, vertical = 2.dp),
            )
        }
    }
}
