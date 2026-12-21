package com.newtube.mobile.ui.playback;

import android.content.ContentUris;
import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.provider.MediaStore;

import androidx.annotation.NonNull;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Reads photos from the device gallery via MediaStore, grouped by year-month.
 */
final class SlideshowPhotoLoader {

    /** One photo entry. */
    static final class PhotoEntry {
        final Uri uri;
        final String yearMonth; // "2024-01"
        final long dateTakenMs;

        PhotoEntry(Uri uri, String yearMonth, long dateTakenMs) {
            this.uri = uri;
            this.yearMonth = yearMonth;
            this.dateTakenMs = dateTakenMs;
        }
    }

    /** Month group for the picker UI. */
    static final class MonthGroup {
        final String key; // "2024-01"
        final String label; // "January 2024"
        final int count;

        MonthGroup(String key, String label, int count) {
            this.key = key;
            this.label = label;
            this.count = count;
        }
    }

    private SlideshowPhotoLoader() {
    }

    /**
     * Load all photos grouped by year-month, most recent first.
     * Uses DATE_TAKEN if available, falls back to DATE_ADDED.
     */
    @NonNull
    static Map<String, List<PhotoEntry>> loadGrouped(@NonNull Context context) {
        Map<String, List<PhotoEntry>> groups = new LinkedHashMap<>();

        Uri collection = MediaStore.Images.Media.EXTERNAL_CONTENT_URI;
        String[] projection = {
                MediaStore.Images.Media._ID,
                MediaStore.Images.Media.DATE_TAKEN,
                MediaStore.Images.Media.DATE_ADDED,
        };

        String sortOrder = MediaStore.Images.Media.DATE_TAKEN + " DESC, "
                + MediaStore.Images.Media.DATE_ADDED + " DESC";

        try (Cursor cursor = context.getContentResolver().query(
                collection, projection, null, null, sortOrder)) {
            if (cursor == null) return groups;

            int idCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID);
            int takenCol = cursor.getColumnIndex(MediaStore.Images.Media.DATE_TAKEN);
            int addedCol = cursor.getColumnIndex(MediaStore.Images.Media.DATE_ADDED);

            Calendar cal = Calendar.getInstance();

            while (cursor.moveToNext()) {
                long id = cursor.getLong(idCol);
                Uri uri = ContentUris.withAppendedId(collection, id);

                long dateTakenMs = 0;
                if (takenCol >= 0) {
                    dateTakenMs = cursor.getLong(takenCol);
                }
                if (dateTakenMs <= 0 && addedCol >= 0) {
                    // DATE_ADDED is in seconds, convert to ms
                    dateTakenMs = cursor.getLong(addedCol) * 1000;
                }
                if (dateTakenMs <= 0) {
                    dateTakenMs = System.currentTimeMillis();
                }

                cal.setTimeInMillis(dateTakenMs);
                int year = cal.get(Calendar.YEAR);
                int month = cal.get(Calendar.MONTH) + 1;
                String key = String.format(Locale.US, "%04d-%02d", year, month);

                List<PhotoEntry> list = groups.get(key);
                if (list == null) {
                    list = new ArrayList<>();
                    groups.put(key, list);
                }
                list.add(new PhotoEntry(uri, key, dateTakenMs));
            }
        }

        return groups;
    }

    /**
     * Build month groups from a grouped map.
     */
    @NonNull
    static List<MonthGroup> buildMonthGroups(@NonNull Map<String, List<PhotoEntry>> grouped) {
        List<MonthGroup> result = new ArrayList<>();
        String[] monthNames = {
                "January", "February", "March", "April", "May", "June",
                "July", "August", "September", "October", "November", "December"
        };

        for (Map.Entry<String, List<PhotoEntry>> entry : grouped.entrySet()) {
            String key = entry.getKey();
            int year = Integer.parseInt(key.substring(0, 4));
            int month = Integer.parseInt(key.substring(5, 7));
            String label = monthNames[month - 1] + " " + year;
            result.add(new MonthGroup(key, label, entry.getValue().size()));
        }

        return result;
    }

    /**
     * Collect photos from the given months.
     */
    @NonNull
    static List<Uri> collectFromMonths(@NonNull Map<String, List<PhotoEntry>> grouped,
                                       @NonNull Set<String> months) {
        List<Uri> result = new ArrayList<>();
        for (String m : months) {
            List<PhotoEntry> entries = grouped.get(m);
            if (entries != null) {
                for (PhotoEntry e : entries) {
                    result.add(e.uri);
                }
            }
        }
        return result;
    }

    /**
     * Parse saved URI strings into Uris.
     */
    @NonNull
    static List<Uri> parseUris(@NonNull List<String> uriStrings) {
        List<Uri> result = new ArrayList<>();
        for (String s : uriStrings) {
            result.add(Uri.parse(s));
        }
        return result;
    }

    /**
     * Shuffle a list of URIs (returns a new shuffled copy).
     */
    @NonNull
    static List<Uri> shuffle(@NonNull List<Uri> photos) {
        List<Uri> shuffled = new ArrayList<>(photos);
        Collections.shuffle(shuffled);
        return shuffled;
    }
}
