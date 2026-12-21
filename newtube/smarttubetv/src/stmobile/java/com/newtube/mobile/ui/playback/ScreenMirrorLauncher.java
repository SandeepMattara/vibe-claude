package com.newtube.mobile.ui.playback;

import android.Manifest;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.content.ActivityNotFoundException;
import android.content.ComponentName;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.provider.Settings;

import androidx.activity.result.ActivityResultLauncher;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.liskovsoft.smartyoutubetv2.tv.R;

/**
 * Opens the system's wireless-display / screen-mirroring settings, with Bluetooth pre-check
 * (vivo X300 Pro requires Bluetooth for Miracast pairing).
 *
 * <p>Flow: check Bluetooth → request enable if off → open cast settings → fallback vendor intents
 * → manual instructions dialog.</p>
 *
 * <p>The app does NOT pair Bluetooth or discover TVs itself; the system handles that.</p>
 */
final class ScreenMirrorLauncher {

    /** Request code for Bluetooth enable (used with the activity-result launcher). */
    static final int RC_BLUETOOTH_ENABLE = 9001;

    /**
     * Vendor-specific intents to open the screen-mirroring settings, tried in order after the
     * standard {@link Settings#ACTION_CAST_SETTINGS} fails. Easy to extend: add new entries here.
     */
    private static final Intent[] VENDOR_INTENTS = {
            // vivo "Smart Mirroring" / "Trình chiếu màn hình"
            new Intent().setComponent(new ComponentName(
                    "com.vivo.abe", "com.vivo.permissionmanager.activity.WirelessDisplayActivity")),
            // vivo alternative path
            new Intent().setComponent(new ComponentName(
                    "com.android.settings", "com.android.settings.wfd.WifiDisplaySettings")),
            // Samsung Smart View
            new Intent("com.samsung.wfd.LAUNCH_WFD_PICKER_DLG"),
            // Xiaomi wireless display
            new Intent().setComponent(new ComponentName(
                    "com.android.settings", "com.android.settings.wifi.WifiDisplaySettings")),
            // Huawei wireless projection
            new Intent().setComponent(new ComponentName(
                    "com.huawei.hmssettings",
                    "com.huawei.hmssettings.wirelesssharing.WirelessProjectionActivity")),
            // Generic wireless display settings
            new Intent(Settings.ACTION_WIFI_SETTINGS),
    };

    private ScreenMirrorLauncher() {
    }

    /**
     * Entry point: starts the screen-mirror flow.
     *
     * @param activity              the hosting Activity
     * @param btEnableLauncher      an activity-result launcher registered for Bluetooth enable
     * @param permissionLauncher    an activity-result launcher registered for BLUETOOTH_CONNECT
     */
    static void launch(@NonNull Activity activity,
                       @NonNull ActivityResultLauncher<Intent> btEnableLauncher,
                       @NonNull ActivityResultLauncher<String> permissionLauncher) {
        // Step 1: check BLUETOOTH_CONNECT permission on API 31+
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (ContextCompat.checkSelfPermission(activity, Manifest.permission.BLUETOOTH_CONNECT)
                    != PackageManager.PERMISSION_GRANTED) {
                permissionLauncher.launch(Manifest.permission.BLUETOOTH_CONNECT);
                return;
            }
        }

        // Step 2: check if Bluetooth is on
        BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
        if (bt != null && !bt.isEnabled()) {
            Intent enableBt = new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE);
            btEnableLauncher.launch(enableBt);
            return;
        }

        // Step 3: Bluetooth is on (or absent) → open cast settings
        openCastSettings(activity);
    }

    /**
     * Called after Bluetooth was successfully enabled (from the BT-enable result callback).
     */
    static void onBluetoothEnabled(@NonNull Activity activity) {
        openCastSettings(activity);
    }

    /**
     * Called after BLUETOOTH_CONNECT permission was granted (from the permission result callback).
     * Re-runs the Bluetooth check.
     */
    static void onPermissionGranted(@NonNull Activity activity,
                                    @NonNull ActivityResultLauncher<Intent> btEnableLauncher) {
        BluetoothAdapter bt = BluetoothAdapter.getDefaultAdapter();
        if (bt != null && !bt.isEnabled()) {
            Intent enableBt = new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE);
            btEnableLauncher.launch(enableBt);
        } else {
            openCastSettings(activity);
        }
    }

    private static void openCastSettings(@NonNull Activity activity) {
        // Try the standard Cast settings first
        try {
            activity.startActivity(new Intent(Settings.ACTION_CAST_SETTINGS));
            return;
        } catch (ActivityNotFoundException ignored) {
        }

        // Try vendor-specific intents
        for (Intent vendor : VENDOR_INTENTS) {
            try {
                activity.startActivity(vendor);
                return;
            } catch (ActivityNotFoundException | SecurityException ignored) {
            }
        }

        // All failed → show manual instructions
        showManualInstructions(activity);
    }

    private static void showManualInstructions(@NonNull Activity activity) {
        new AlertDialog.Builder(activity)
                .setTitle(R.string.screen_mirror_title)
                .setMessage(R.string.screen_mirror_manual_instructions)
                .setPositiveButton(android.R.string.ok, null)
                .show();
    }
}
