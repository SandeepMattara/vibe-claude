package com.hung.vibefood

import android.Manifest
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.ui.C
import com.hung.vibefood.ui.MainViewModel
import com.hung.vibefood.ui.MyPlacesScreen
import com.hung.vibefood.ui.NearbyScreen
import com.hung.vibefood.ui.SettingsScreen
import com.hung.vibefood.ui.VibeTheme

class MainActivity : ComponentActivity() {
    private val vm: MainViewModel by viewModels()

    private val permLauncher = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { res ->
        vm.onPermissionResult(res.values.any { it })
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // Giống LeicaLook: tự bật lại dịch vụ Trợ năng của app nếu có quyền và Android đã tắt nó
        com.hung.vibefood.ai.GeminiBridge.ensureEnabled(this)
        setContent {
            VibeTheme {
                LaunchedEffect(Unit) {
                    if ((application as VibeFoodApp).location.hasPermission()) vm.locate()
                    else requestLocation()
                }
                App(vm, onRequestLocation = ::requestLocation)
            }
        }
    }

    private fun requestLocation() = permLauncher.launch(
        arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
    )
}

@Composable
private fun App(vm: MainViewModel, onRequestLocation: () -> Unit) {
    var tab by rememberSaveable { mutableIntStateOf(0) }
    val ui by vm.ui.collectAsStateWithLifecycle()
    Column(Modifier.fillMaxSize().background(C.Bg).statusBarsPadding()) {
        Box(Modifier.weight(1f).fillMaxWidth()) {
            when (tab) {
                0 -> NearbyScreen(vm, ui, onRequestLocation)
                1 -> MyPlacesScreen(vm)
                else -> SettingsScreen(vm)
            }
        }
        HorizontalDivider(color = C.CardBorder)
        Row(Modifier.fillMaxWidth().background(C.Bg).navigationBarsPadding().height(72.dp)) {
            TabItem("Quanh đây", Icons.Filled.Home, tab == 0) { tab = 0 }
            TabItem("Quán của tôi", Icons.Filled.Place, tab == 1) { tab = 1 }
            TabItem("Cài đặt", Icons.Filled.Settings, tab == 2) { tab = 2 }
        }
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.TabItem(
    label: String, icon: ImageVector, selected: Boolean, onClick: () -> Unit,
) {
    val color = if (selected) C.Accent else C.Sub
    Column(
        Modifier.weight(1f).fillMaxHeight().clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = androidx.compose.foundation.layout.Arrangement.Center,
    ) {
        Icon(icon, null, tint = color, modifier = Modifier.size(24.dp))
        Spacer(Modifier.height(4.dp))
        Text(label, color = color, fontSize = 12.sp, fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium)
    }
}
