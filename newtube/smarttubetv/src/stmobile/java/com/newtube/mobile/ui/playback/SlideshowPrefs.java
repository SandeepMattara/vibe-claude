package com.newtube.mobile.ui.playback;

import android.content.Context;
import android.content.SharedPreferences;

import androidx.annotation.NonNull;

import org.json.JSONArray;
import org.json.JSONException;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Persists slideshow configuration and the saved photo selection via SharedPreferences.
 *
 * <p>Saved selections are stored as: selected months ("2024-01", "2023-12", ...)
 * and/or individual photo URIs. The slideshow reads whichever is present and unions them.</p>
 */
final class SlideshowPrefs {

    private static final String PREFS_NAME = "slideshow_prefs";
    private static final String KEY_INTERVAL_MS = "interval_ms";
    private static final String KEY_CROSSFADE = "crossfade_enabled";
    private static final String KEY_SAVED_MONTHS = "saved_months";
    private static final String KEY_SAVED_URIS = "saved_uris";

    /** Default slide interval: 5 seconds. */
    static final int DEFAULT_INTERVAL_MS = 5_000;

    private SlideshowPrefs() {
    }

    private static SharedPreferences prefs(@NonNull Context context) {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
    }

    // ---- Interval ----

    static int getIntervalMs(@NonNull Context context) {
        return prefs(context).getInt(KEY_INTERVAL_MS, DEFAULT_INTERVAL_MS);
    }

    static void setIntervalMs(@NonNull Context context, int ms) {
        prefs(context).edit().putInt(KEY_INTERVAL_MS, ms).apply();
    }

    // ---- Crossfade ----

    static boolean isCrossfadeEnabled(@NonNull Context context) {
        return prefs(context).getBoolean(KEY_CROSSFADE, true);
    }

    static void setCrossfadeEnabled(@NonNull Context context, boolean enabled) {
        prefs(context).edit().putBoolean(KEY_CROSSFADE, enabled).apply();
    }

    // ---- Saved months ----

    @NonNull
    static Set<String> getSavedMonths(@NonNull Context context) {
        String json = prefs(context).getString(KEY_SAVED_MONTHS, "[]");
        Set<String> result = new HashSet<>();
        try {
            JSONArray array = new JSONArray(json);
            for (int i = 0; i < array.length(); i++) {
                result.add(array.getString(i));
            }
        } catch (JSONException ignored) {
        }
        return result;
    }

    static void setSavedMonths(@NonNull Context context, @NonNull Set<String> months) {
        JSONArray array = new JSONArray();
        for (String m : months) {
            array.put(m);
        }
        prefs(context).edit().putString(KEY_SAVED_MONTHS, array.toString()).apply();
    }

    // ---- Saved individual URIs ----

    @NonNull
    static List<String> getSavedUris(@NonNull Context context) {
        String json = prefs(context).getString(KEY_SAVED_URIS, "[]");
        List<String> result = new ArrayList<>();
        try {
            JSONArray array = new JSONArray(json);
            for (int i = 0; i < array.length(); i++) {
                result.add(array.getString(i));
            }
        } catch (JSONException ignored) {
        }
        return result;
    }

    static void setSavedUris(@NonNull Context context, @NonNull List<String> uris) {
        JSONArray array = new JSONArray();
        for (String u : uris) {
            array.put(u);
        }
        prefs(context).edit().putString(KEY_SAVED_URIS, array.toString()).apply();
    }

    // ---- Has saved selection ----

    static boolean hasSavedSelection(@NonNull Context context) {
        return !getSavedMonths(context).isEmpty() || !getSavedUris(context).isEmpty();
    }

    static int savedCount(@NonNull Context context) {
        return getSavedMonths(context).size() + getSavedUris(context).size();
    }

    static void clearSaved(@NonNull Context context) {
        prefs(context).edit()
                .remove(KEY_SAVED_MONTHS)
                .remove(KEY_SAVED_URIS)
                .apply();
    }
}
