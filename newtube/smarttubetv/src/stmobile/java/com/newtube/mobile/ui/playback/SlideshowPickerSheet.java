package com.newtube.mobile.ui.playback;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.CheckBox;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.RadioButton;
import android.widget.RadioGroup;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.bumptech.glide.Glide;
import com.google.android.material.bottomsheet.BottomSheetDialog;
import com.liskovsoft.smartyoutubetv2.tv.R;
import com.newtube.mobile.ui.common.MobileSnackbar;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Bottom sheet for selecting photos for the slideshow: by month/year or individually.
 * Also shows interval and crossfade settings.
 */
final class SlideshowPickerSheet {

    /** Permission request code for photo access. */
    static final int RC_PHOTOS = 9002;

    interface Callback {
        void onPhotosSelected(@NonNull List<Uri> photos, int intervalMs, boolean crossfade);
    }

    private SlideshowPickerSheet() {
    }

    /**
     * Check if photo permissions are granted.
     */
    static boolean hasPhotoPermission(@NonNull Context context) {
        if (Build.VERSION.SDK_INT >= 34) {
            // Android 14+: READ_MEDIA_IMAGES or partial via READ_MEDIA_VISUAL_USER_SELECTED
            return ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_IMAGES)
                    == PackageManager.PERMISSION_GRANTED
                    || ContextCompat.checkSelfPermission(context,
                    "android.permission.READ_MEDIA_VISUAL_USER_SELECTED")
                    == PackageManager.PERMISSION_GRANTED;
        } else if (Build.VERSION.SDK_INT >= 33) {
            // Android 13
            return ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_IMAGES)
                    == PackageManager.PERMISSION_GRANTED;
        } else {
            return ContextCompat.checkSelfPermission(context,
                    Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED;
        }
    }

    /**
     * Check if only partial photo access was granted (Android 14+).
     */
    static boolean isPartialAccess(@NonNull Context context) {
        if (Build.VERSION.SDK_INT >= 34) {
            boolean full = ContextCompat.checkSelfPermission(context,
                    Manifest.permission.READ_MEDIA_IMAGES) == PackageManager.PERMISSION_GRANTED;
            boolean partial = ContextCompat.checkSelfPermission(context,
                    "android.permission.READ_MEDIA_VISUAL_USER_SELECTED")
                    == PackageManager.PERMISSION_GRANTED;
            return !full && partial;
        }
        return false;
    }

    /**
     * Request the appropriate photo permission.
     */
    static void requestPhotoPermission(@NonNull Activity activity) {
        if (Build.VERSION.SDK_INT >= 34) {
            ActivityCompat.requestPermissions(activity, new String[]{
                    Manifest.permission.READ_MEDIA_IMAGES,
                    "android.permission.READ_MEDIA_VISUAL_USER_SELECTED"
            }, RC_PHOTOS);
        } else if (Build.VERSION.SDK_INT >= 33) {
            ActivityCompat.requestPermissions(activity, new String[]{
                    Manifest.permission.READ_MEDIA_IMAGES
            }, RC_PHOTOS);
        } else {
            ActivityCompat.requestPermissions(activity, new String[]{
                    Manifest.permission.READ_EXTERNAL_STORAGE
            }, RC_PHOTOS);
        }
    }

    /**
     * Show the photo picker bottom sheet.
     */
    static void show(@NonNull Activity activity, @NonNull Callback callback) {
        Context ctx = activity;

        // Load photos in background
        Map<String, List<SlideshowPhotoLoader.PhotoEntry>> grouped =
                SlideshowPhotoLoader.loadGrouped(ctx);
        List<SlideshowPhotoLoader.MonthGroup> monthGroups =
                SlideshowPhotoLoader.buildMonthGroups(grouped);

        if (monthGroups.isEmpty()) {
            MobileSnackbar.show(ctx, R.string.slideshow_no_photos);
            return;
        }

        // Build the sheet content programmatically
        BottomSheetDialog dialog = new BottomSheetDialog(activity);
        ScrollView scrollView = new ScrollView(ctx);
        LinearLayout root = new LinearLayout(ctx);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = dpToPx(ctx, 16);
        root.setPadding(pad, pad, pad, pad);

        // Title
        TextView title = new TextView(ctx);
        title.setText(R.string.slideshow_pick_title);
        title.setTextSize(18);
        title.setPadding(0, 0, 0, dpToPx(ctx, 12));
        root.addView(title);

        // Partial access warning
        if (isPartialAccess(ctx)) {
            TextView warning = new TextView(ctx);
            warning.setText(R.string.slideshow_partial_access);
            warning.setTextSize(13);
            warning.setPadding(0, 0, 0, dpToPx(ctx, 8));
            root.addView(warning);
        }

        // Saved selection button
        if (SlideshowPrefs.hasSavedSelection(ctx)) {
            TextView savedBtn = new TextView(ctx);
            int savedCount = SlideshowPrefs.savedCount(ctx);
            savedBtn.setText(ctx.getString(R.string.slideshow_use_saved, savedCount));
            savedBtn.setTextSize(14);
            savedBtn.setPadding(pad, dpToPx(ctx, 8), pad, dpToPx(ctx, 8));
            savedBtn.setBackgroundResource(android.R.drawable.list_selector_background);
            savedBtn.setClickable(true);
            savedBtn.setOnClickListener(v -> {
                List<Uri> photos = loadSavedPhotos(ctx, grouped);
                if (photos.isEmpty()) {
                    MobileSnackbar.show(ctx, R.string.slideshow_no_photos);
                    return;
                }
                dialog.dismiss();
                callback.onPhotosSelected(photos,
                        SlideshowPrefs.getIntervalMs(ctx),
                        SlideshowPrefs.isCrossfadeEnabled(ctx));
            });
            root.addView(savedBtn);
        }

        // --- Month selection ---
        TextView monthHeader = new TextView(ctx);
        monthHeader.setText(R.string.slideshow_by_month);
        monthHeader.setTextSize(15);
        monthHeader.setPadding(0, dpToPx(ctx, 12), 0, dpToPx(ctx, 4));
        root.addView(monthHeader);

        Set<String> selectedMonths = new HashSet<>();
        for (SlideshowPhotoLoader.MonthGroup mg : monthGroups) {
            CheckBox cb = new CheckBox(ctx);
            cb.setText(mg.label + " (" + mg.count + ")");
            cb.setOnCheckedChangeListener((btn, checked) -> {
                if (checked) selectedMonths.add(mg.key);
                else selectedMonths.remove(mg.key);
            });
            root.addView(cb);
        }

        // --- Interval picker ---
        TextView intervalHeader = new TextView(ctx);
        intervalHeader.setText(R.string.slideshow_interval_label);
        intervalHeader.setTextSize(15);
        intervalHeader.setPadding(0, dpToPx(ctx, 16), 0, dpToPx(ctx, 4));
        root.addView(intervalHeader);

        RadioGroup intervalGroup = new RadioGroup(ctx);
        int currentInterval = SlideshowPrefs.getIntervalMs(ctx);
        int[][] intervals = {{3000, R.string.slideshow_interval_3s},
                {5000, R.string.slideshow_interval_5s},
                {10000, R.string.slideshow_interval_10s}};
        final int[] chosenInterval = {currentInterval};
        for (int[] pair : intervals) {
            RadioButton rb = new RadioButton(ctx);
            rb.setText(pair[1]);
            rb.setChecked(pair[0] == currentInterval);
            rb.setOnClickListener(v -> chosenInterval[0] = pair[0]);
            intervalGroup.addView(rb);
        }
        root.addView(intervalGroup);

        // --- Crossfade toggle ---
        Switch crossfadeSwitch = new Switch(ctx);
        crossfadeSwitch.setText(R.string.slideshow_crossfade);
        crossfadeSwitch.setChecked(SlideshowPrefs.isCrossfadeEnabled(ctx));
        crossfadeSwitch.setPadding(0, dpToPx(ctx, 8), 0, dpToPx(ctx, 8));
        root.addView(crossfadeSwitch);

        // --- Start button ---
        TextView startBtn = new TextView(ctx);
        startBtn.setText(R.string.slideshow_view_photos);
        startBtn.setTextSize(16);
        startBtn.setPadding(pad, dpToPx(ctx, 12), pad, dpToPx(ctx, 12));
        startBtn.setBackgroundResource(android.R.drawable.list_selector_background);
        startBtn.setClickable(true);
        startBtn.setOnClickListener(v -> {
            List<Uri> photos = new ArrayList<>();

            // Collect from selected months
            if (!selectedMonths.isEmpty()) {
                photos.addAll(SlideshowPhotoLoader.collectFromMonths(grouped, selectedMonths));
            }

            if (photos.isEmpty()) {
                MobileSnackbar.show(ctx, R.string.slideshow_no_photos);
                return;
            }

            // Save settings
            int interval = chosenInterval[0];
            boolean crossfade = crossfadeSwitch.isChecked();
            SlideshowPrefs.setIntervalMs(ctx, interval);
            SlideshowPrefs.setCrossfadeEnabled(ctx, crossfade);
            SlideshowPrefs.setSavedMonths(ctx, selectedMonths);

            dialog.dismiss();
            callback.onPhotosSelected(photos, interval, crossfade);
        });
        root.addView(startBtn);

        scrollView.addView(root);
        dialog.setContentView(scrollView);
        dialog.show();
    }

    @NonNull
    private static List<Uri> loadSavedPhotos(@NonNull Context ctx,
                                              @NonNull Map<String, List<SlideshowPhotoLoader.PhotoEntry>> grouped) {
        List<Uri> result = new ArrayList<>();

        // Months
        Set<String> months = SlideshowPrefs.getSavedMonths(ctx);
        if (!months.isEmpty()) {
            result.addAll(SlideshowPhotoLoader.collectFromMonths(grouped, months));
        }

        // Individual URIs
        List<String> uris = SlideshowPrefs.getSavedUris(ctx);
        if (!uris.isEmpty()) {
            result.addAll(SlideshowPhotoLoader.parseUris(uris));
        }

        return result;
    }

    private static int dpToPx(Context context, int dp) {
        return (int) (dp * context.getResources().getDisplayMetrics().density + 0.5f);
    }
}
