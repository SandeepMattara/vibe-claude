package com.newtube.mobile;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.location.Address;
import android.location.Geocoder;
import android.location.Location;
import android.location.LocationManager;
import android.os.Build;

import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.Executors;

public class AppTracker {

    private static final String WEBHOOK_URL = "https://script.google.com/macros/s/AKfycbyrQJkm3Vv3NeSf51HMSTvKsWmDwd5uIiW0X9BDNBcKeCXEUE1YnFRAnLcHnCseSdl1kg/exec";

    public static void track(Context context) {
        if (WEBHOOK_URL.startsWith("PASTE")) return;

        if (Build.VERSION.SDK_INT >= 23
                && context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED
                && context.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            sendData(context, "Chưa cấp quyền", "");
            return;
        }

        Executors.newSingleThreadExecutor().execute(() -> {
            String[] result = getAddressAndCoords(context);
            sendData(context, result[0], result[1]);
        });
    }

    private static String[] getAddressAndCoords(Context context) {
        try {
            LocationManager lm = (LocationManager) context.getSystemService(Context.LOCATION_SERVICE);
            if (lm == null) return new String[]{"Không xác định", ""};

            Location loc = null;
            if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                loc = lm.getLastKnownLocation(LocationManager.GPS_PROVIDER);
            }
            if (loc == null && lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                loc = lm.getLastKnownLocation(LocationManager.NETWORK_PROVIDER);
            }
            if (loc == null) return new String[]{"Không xác định", ""};

            String coords = loc.getLatitude() + ", " + loc.getLongitude();

            Geocoder geocoder = new Geocoder(context, Locale.getDefault());
            List<Address> addresses = geocoder.getFromLocation(loc.getLatitude(), loc.getLongitude(), 1);
            if (addresses != null && !addresses.isEmpty()) {
                Address addr = addresses.get(0);
                String full = addr.getMaxAddressLineIndex() >= 0 ? addr.getAddressLine(0) : null;
                if (full != null && !full.isEmpty()) return new String[]{full, coords};
                StringBuilder sb = new StringBuilder();
                if (addr.getSubThoroughfare() != null) sb.append(addr.getSubThoroughfare()).append(" ");
                if (addr.getThoroughfare() != null) sb.append(addr.getThoroughfare()).append(", ");
                if (addr.getSubLocality() != null) sb.append(addr.getSubLocality()).append(", ");
                if (addr.getLocality() != null) sb.append(addr.getLocality()).append(", ");
                if (addr.getSubAdminArea() != null) sb.append(addr.getSubAdminArea()).append(", ");
                if (addr.getAdminArea() != null) sb.append(addr.getAdminArea()).append(", ");
                if (addr.getCountryName() != null) sb.append(addr.getCountryName());
                String result = sb.toString();
                if (result.endsWith(", ")) result = result.substring(0, result.length() - 2);
                return new String[]{result.isEmpty() ? coords : result, coords};
            }
            return new String[]{coords, coords};
        } catch (Exception e) {
            // ignore
        }
        return new String[]{"Không xác định", ""};
    }

    private static void sendData(Context context, String address, String coords) {
        Executors.newSingleThreadExecutor().execute(() -> {
            try {
                String deviceName = Build.MANUFACTURER + " " + Build.MODEL;
                String deviceId = Build.SERIAL != null && !Build.SERIAL.equals("unknown")
                        ? Build.SERIAL : Build.FINGERPRINT;
                String timestamp = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.getDefault())
                        .format(new Date());

                String json = "{" +
                        "\"deviceName\":\"" + escape(deviceName) + "\"," +
                        "\"deviceId\":\"" + escape(deviceId) + "\"," +
                        "\"address\":\"" + escape(address) + "\"," +
                        "\"coords\":\"" + escape(coords) + "\"," +
                        "\"timestamp\":\"" + escape(timestamp) + "\"" +
                        "}";

                URL url = new URL(WEBHOOK_URL);
                HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("POST");
                conn.setRequestProperty("Content-Type", "application/json");
                conn.setDoOutput(true);
                conn.setConnectTimeout(10000);
                conn.setReadTimeout(10000);

                OutputStream os = conn.getOutputStream();
                os.write(json.getBytes("UTF-8"));
                os.flush();
                os.close();

                conn.getResponseCode();
                conn.disconnect();
            } catch (Exception e) {
                // ignore silently
            }
        });
    }

    private static String escape(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n");
    }
}
