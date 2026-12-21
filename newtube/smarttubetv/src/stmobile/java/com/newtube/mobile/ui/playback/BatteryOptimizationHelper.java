package com.newtube.mobile.ui.playback;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;

import com.liskovsoft.smartyoutubetv2.tv.R;
import com.newtube.mobile.ui.common.MobileSnackbar;

/**
 * Guides the user through disabling battery optimization for NewTube on devices
 * (like vivo) that aggressively kill background apps.
 *
 * <p>Shows a dialog explaining why it's needed, with a button to open the system
 * battery optimization settings or directly request exemption.</p>
 */
final class BatteryOptimizationHelper {

    private BatteryOptimizationHelper() {
    }

    /**
     * Check if battery optimization is already disabled for this app.
     */
    static boolean isIgnoringBatteryOptimizations(@NonNull Context context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PowerManager pm = (PowerManager) context.getSystemService(Context.POWER_SERVICE);
            return pm != null && pm.isIgnoringBatteryOptimizations(context.getPackageName());
        }
        return true; // Not applicable below Android 6
    }

    /**
     * Show the battery optimization guidance dialog.
     */
    static void showGuide(@NonNull Activity activity) {
        if (isIgnoringBatteryOptimizations(activity)) {
            MobileSnackbar.show(activity, R.string.battery_optimization_done);
            return;
        }

        new AlertDialog.Builder(activity)
                .setTitle(R.string.battery_optimization_title)
                .setMessage(R.string.battery_optimization_message)
                .setPositiveButton(R.string.battery_optimization_button, (d, w) -> {
                    openBatterySettings(activity);
                })
                .setNegativeButton(android.R.string.cancel, null)
                .show();
    }

    private static void openBatterySettings(@NonNull Activity activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                // Try direct exemption request first
                Intent intent = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
                intent.setData(Uri.parse("package:" + activity.getPackageName()));
                activity.startActivity(intent);
                return;
            } catch (Exception ignored) {
            }

            try {
                // Fall back to general battery optimization list
                Intent intent = new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS);
                activity.startActivity(intent);
                return;
            } catch (Exception ignored) {
            }
        }

        // Last resort: general battery settings
        try {
            activity.startActivity(new Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS));
        } catch (Exception ignored) {
            MobileSnackbar.show(activity, R.string.battery_optimization_message);
        }
    }
}
