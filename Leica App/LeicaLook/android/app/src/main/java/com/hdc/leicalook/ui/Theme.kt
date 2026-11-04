package com.hdc.leicalook.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt

val LeicaRed = Color(0xFFE2001A)
val Gold = Color(0xFFFFC107)

private val scheme = darkColorScheme(
    primary = LeicaRed, onPrimary = Color.White,
    background = Color(0xFF101010), onBackground = Color(0xFFEDEDED),
    surface = Color(0xFF181818), onSurface = Color(0xFFEDEDED),
    surfaceVariant = Color(0xFF242424), onSurfaceVariant = Color(0xFFA6A6A6),
    secondaryContainer = Color(0xFF3A1A1E), onSecondaryContainer = Color.White,
    surfaceContainer = Color(0xFF1B1B1B), surfaceContainerHigh = Color(0xFF222222),
    outline = Color(0xFF444444), outlineVariant = Color(0xFF2E2E2E),
    error = Color(0xFFFF6B6B),
)

@Composable
fun LeicaTheme(content: @Composable () -> Unit) = MaterialTheme(colorScheme = scheme) {
    androidx.compose.runtime.CompositionLocalProvider(androidx.compose.material3.LocalContentColor provides scheme.onBackground, content = content)
}

@Composable
fun LabeledSlider(
    label: String, value: Int, range: IntRange, display: (Int) -> String = { if (it > 0) "+$it" else "$it" },
    onChange: (Int) -> Unit,
) {
    Column(Modifier.fillMaxWidth()) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text(L(label), style = MaterialTheme.typography.bodyMedium)
            Text(display(value), style = MaterialTheme.typography.bodyMedium, color = if (value != 0) LeicaRed else MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Slider(
            value = value.toFloat(), onValueChange = { onChange(it.roundToInt()) },
            valueRange = range.first.toFloat()..range.last.toFloat(),
            steps = 0,
            colors = SliderDefaults.colors(thumbColor = LeicaRed, activeTrackColor = LeicaRed),
        )
    }
}

@Composable
fun ChipChoice(label: String, options: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(vertical = 2.dp)) {
        Text(L(label), style = MaterialTheme.typography.bodyMedium)
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp), contentPadding = PaddingValues(vertical = 4.dp)) {
            items(options.size) { i ->
                FilterChip(selected = i == selected, onClick = { onSelect(i) }, label = { Text(L(options[i])) })
            }
        }
    }
}
