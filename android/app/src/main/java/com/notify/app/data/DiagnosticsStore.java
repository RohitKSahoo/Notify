package com.notify.app.data;

import android.content.Context;
import android.content.SharedPreferences;

import java.util.HashMap;
import java.util.Map;

/**
 * Lightweight local diagnostic counters (zero notification content or PII).
 */
public final class DiagnosticsStore {
    private static final String PREFS_NAME = "notify_diagnostics";

    private DiagnosticsStore() {}

    private static SharedPreferences prefs(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
    }

    public static synchronized void increment(Context context, String key) {
        SharedPreferences p = prefs(context);
        p.edit().putLong(key, p.getLong(key, 0L) + 1L).apply();
    }

    public static synchronized Map<String, Object> snapshot(Context context) {
        SharedPreferences p = prefs(context);
        Map<String, Object> map = new HashMap<>();
        map.put("detected", p.getLong("detected", 0L));
        map.put("filtered", p.getLong("filtered", 0L));
        map.put("attempted", p.getLong("attempted", 0L));
        map.put("spoken", p.getLong("spoken", 0L));
        map.put("ttsErrors", p.getLong("ttsErrors", 0L));
        map.put("audioFocusFailures", p.getLong("audioFocusFailures", 0L));
        return map;
    }

    public static synchronized void clear(Context context) {
        prefs(context).edit().clear().apply();
    }
}
