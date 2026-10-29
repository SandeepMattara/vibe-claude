package com.hung.vibefood.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.util.Intents

@Composable
fun MyPlacesScreen(vm: MainViewModel) {
    val list by vm.myPlaces.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var showAdd by remember { mutableStateOf(false) }
    var detail by remember { mutableStateOf<PlaceItem?>(null) }
    val items = with(vm.repo) { list.map { (m, d) -> m.toItem(d) } }

    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 100.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            item { Text("Quán của tôi", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = C.Text) }
            item { Text("${items.size} quán tự thêm · gần nhất trước", fontSize = 12.sp, color = C.Sub) }
            if (items.isEmpty()) item {
                Text("Chưa có quán nào. Bấm + để thêm quán Google không hiển thị.", color = C.Sub, modifier = Modifier.padding(vertical = 24.dp))
            }
            items(items, key = { it.key }) { p ->
                PlaceCard(p, onClick = { Intents.navigate(context, p) }, onLongClick = { detail = p })
            }
        }
        Box(
            Modifier.align(Alignment.BottomEnd).padding(end = 20.dp, bottom = 20.dp)
                .size(56.dp).clip(CircleShape).background(C.Text).clickable { showAdd = true },
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Filled.Add, "Thêm quán", tint = Color.White) }
    }
    if (showAdd) ManualPlaceDialog(vm, null) { showAdd = false }
    detail?.let { PlaceDetailSheet(vm, it) { detail = null } }
}
