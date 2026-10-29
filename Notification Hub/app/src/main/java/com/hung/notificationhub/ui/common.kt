package com.hung.notificationhub.ui

import android.graphics.drawable.Drawable
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.core.graphics.drawable.toBitmap
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.CreationExtras
import com.hung.notificationhub.NotificationHubApp

@Composable
fun AppIcon(drawable: Drawable?, size: Dp = 40.dp) {
    if (drawable == null) return
    val bitmap = remember(drawable) { drawable.toBitmap(96, 96).asImageBitmap() }
    Image(bitmap = bitmap, contentDescription = null, modifier = Modifier.size(size))
}

/** Factory gọn cho ViewModel cần NotificationHubApp. */
inline fun <reified VM : ViewModel> hubViewModelFactory(
    crossinline create: (NotificationHubApp) -> VM,
): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
    override fun <T : ViewModel> create(modelClass: Class<T>, extras: CreationExtras): T {
        val app = extras[ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY] as NotificationHubApp
        @Suppress("UNCHECKED_CAST")
        return create(app) as T
    }
}
