package com.hung.vibefood.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.data.Source
import com.hung.vibefood.util.Geo
import com.hung.vibefood.util.timeAgo

@Composable
fun Tag(text: String, bg: Color, fg: Color) {
    Text(
        text, color = fg, fontSize = 12.sp, fontWeight = FontWeight.Medium, maxLines = 1,
        modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(bg).padding(horizontal = 6.dp, vertical = 2.dp),
    )
}

@Composable
fun SourceTag(p: PlaceItem) = when (p.source) {
    Source.API -> Tag(p.sourceLabel, C.GoogleBg, C.GoogleFg)
    Source.MANUAL -> Tag("Tự thêm", C.ManualBg, C.ManualFg)
}

private fun daysAgo(ts: Long): String {
    val d = ((System.currentTimeMillis() - ts) / 86_400_000L).toInt()
    return if (d <= 0) "cập nhật hôm nay" else "cập nhật $d ngày trước"
}

/** Thẻ quán: bấm = mở Google Maps, nhấn giữ = mở chi tiết. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun PlaceCard(p: PlaceItem, onClick: () -> Unit, onLongClick: () -> Unit, onAskGemini: (() -> Unit)? = null) {
    val shape = RoundedCornerShape(14.dp)
    Column(
        Modifier.fillMaxWidth().clip(shape).background(C.Card).border(1.dp, C.CardBorder, shape)
            .combinedClickable(onClick = onClick, onLongClick = onLongClick)
            .padding(horizontal = 16.dp, vertical = 14.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (p.isFavorite) {
                Icon(Icons.Filled.Star, null, tint = C.Star, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(4.dp))
            }
            Text(
                p.name, fontSize = 16.sp, fontWeight = FontWeight.Medium, color = C.Text,
                maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
            )
            if (p.isNew) { Spacer(Modifier.width(6.dp)); Tag("Mới", C.NewBg, C.NewFg) }
            Spacer(Modifier.width(8.dp))
            Text(
                if (p.source == Source.MANUAL && p.lat == null) "chưa có tọa độ" else Geo.formatDistance(p.distance),
                fontSize = 13.sp, color = C.Sub,
            )
        }
        Spacer(Modifier.height(6.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            SourceTag(p)
            Spacer(Modifier.width(8.dp))
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = C.Sub2)) { append(p.category) }
                    append(" · "); append(p.address)
                },
                fontSize = 13.sp, color = C.Sub, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Spacer(Modifier.height(6.dp))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            if (p.source == Source.API) {
                // Cùng format với quán tự thêm; có rating (từ Google Maps qua Apify) thì hiện thêm
                if (p.rating != null) {
                    Icon(Icons.Filled.Star, null, tint = C.Star, modifier = Modifier.size(16.dp))
                    Text(p.ratingText, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = C.Text)
                    Text("(${p.ratingCount ?: 0})", fontSize = 13.sp, color = C.Sub)
                }
                p.myScore?.let { Text("Điểm của tôi: $it/5", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = C.Sub2) }
                if (p.rating == null && p.myScore == null) Text("Chưa có đánh giá", fontSize = 13.sp, color = C.Sub)
                Spacer(Modifier.weight(1f))
                p.lastUpdated?.let { Text(daysAgo(it), fontSize = 12.sp, color = C.Sub) }
                onAskGemini?.let { GeminiChip(it) }
            } else {
                Text(p.ratingText, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = C.Sub2)
                p.note?.takeIf { it.isNotBlank() }?.let {
                    Text(" · $it", fontSize = 13.sp, color = C.Sub, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                }
                Spacer(Modifier.weight(1f))
                onAskGemini?.let { GeminiChip(it) }
            }
        }
    }
}

fun minutesAgo(ts: Long?) = ts?.let { timeAgo(it) } ?: "chưa quét"

/** Nút nhỏ "✦ Hỏi" trên thẻ quán: nhờ Gemini review quán. */
@Composable
private fun GeminiChip(onClick: () -> Unit) {
    Text(
        "✦ Hỏi", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = C.Accent,
        modifier = Modifier.padding(start = 8.dp).clip(RoundedCornerShape(12.dp)).background(C.ManualBg)
            .clickable(onClick = onClick).padding(horizontal = 10.dp, vertical = 4.dp),
    )
}
