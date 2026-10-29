package com.hung.vibefood.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import com.hung.vibefood.R

object C {
    val Bg = Color(0xFFFBF7F2)
    val Text = Color(0xFF1F1B16)
    val Sub = Color(0xFF6B6259)
    val Sub2 = Color(0xFF4A433B)
    val Accent = Color(0xFFB83A22)
    val CardBorder = Color(0xFFEBE3D9)
    val ChipBorder = Color(0xFFE3D9CC)
    val Card = Color(0xFFFFFFFF)
    val Star = Color(0xFFC8860A)
    val GoogleBg = Color(0xFFE6EEF7); val GoogleFg = Color(0xFF1D4E89)
    val ManualBg = Color(0xFFF8E4D9); val ManualFg = Color(0xFF8A3516)
    val OsmBg = Color(0xFFEDE7F6); val OsmFg = Color(0xFF4A2F7A)
    val NewBg = Color(0xFFE3F1E6); val NewFg = Color(0xFF1F5A32)
    val OfflineBg = Color(0xFFF3E6C8); val OfflineFg = Color(0xFF6A4B0B)
}

// Font đóng gói sẵn trong res/font nên dùng được cả khi offline.
val BeVietnamPro = FontFamily(
    Font(R.font.be_vietnam_pro_regular, FontWeight.Normal),
    Font(R.font.be_vietnam_pro_medium, FontWeight.Medium),
    Font(R.font.be_vietnam_pro_semibold, FontWeight.SemiBold),
    Font(R.font.be_vietnam_pro_bold, FontWeight.Bold),
)

private val base = Typography()
private fun TextStyle.f() = copy(fontFamily = BeVietnamPro)
private val typography = Typography(
    displayLarge = base.displayLarge.f(), displayMedium = base.displayMedium.f(), displaySmall = base.displaySmall.f(),
    headlineLarge = base.headlineLarge.f(), headlineMedium = base.headlineMedium.f(), headlineSmall = base.headlineSmall.f(),
    titleLarge = base.titleLarge.f(), titleMedium = base.titleMedium.f(), titleSmall = base.titleSmall.f(),
    bodyLarge = base.bodyLarge.f(), bodyMedium = base.bodyMedium.f(), bodySmall = base.bodySmall.f(),
    labelLarge = base.labelLarge.f(), labelMedium = base.labelMedium.f(), labelSmall = base.labelSmall.f(),
)

@Composable
fun VibeTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = C.Accent, onPrimary = Color.White,
            background = C.Bg, onBackground = C.Text,
            surface = C.Card, onSurface = C.Text, onSurfaceVariant = C.Sub,
            surfaceContainerHigh = C.Card, surfaceContainerLow = C.Bg,
            outline = C.ChipBorder, secondaryContainer = C.ManualBg,
        ),
        typography = typography,
        content = content,
    )
}
