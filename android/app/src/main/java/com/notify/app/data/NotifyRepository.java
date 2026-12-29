package com.notify.app.data;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Thread-safe local repository backed by SQLite.
 */
public class NotifyRepository {
    private static volatile NotifyRepository instance;
    private final NotifyDbHelper dbHelper;

    private NotifyRepository(Context context) {
        this.dbHelper = new NotifyDbHelper(context);
    }

    public static NotifyRepository getInstance(Context context) {
        if (instance == null) {
            synchronized (NotifyRepository.class) {
                if (instance == null) {
                    instance = new NotifyRepository(context);
                }
            }
        }
        return instance;
    }

    public synchronized GlobalSettings getGlobalSettings() {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        GlobalSettings s = new GlobalSettings();
        try (Cursor c = db.rawQuery("SELECT * FROM global_settings WHERE id = 1", null)) {
            if (c.moveToFirst()) {
                s.masterEnabled = c.getInt(c.getColumnIndexOrThrow("master_enabled")) == 1;
                s.isPaused = c.getInt(c.getColumnIndexOrThrow("is_paused")) == 1;
                s.announceInSilent = c.getInt(c.getColumnIndexOrThrow("announce_in_silent")) == 1;
                s.announceInDnd = c.getInt(c.getColumnIndexOrThrow("announce_in_dnd")) == 1;
                s.defaultAnnouncementMode = c.getString(c.getColumnIndexOrThrow("default_announcement_mode"));
                s.speechLanguage = c.getString(c.getColumnIndexOrThrow("speech_language"));
                s.speechVoice = c.getString(c.getColumnIndexOrThrow("speech_voice"));
                s.speechRate = c.getDouble(c.getColumnIndexOrThrow("speech_rate"));
                s.speechPitch = c.getDouble(c.getColumnIndexOrThrow("speech_pitch"));
                s.maximumTextLength = c.getInt(c.getColumnIndexOrThrow("maximum_text_length"));
                s.bluetoothPreference = c.getString(c.getColumnIndexOrThrow("bluetooth_preference"));
                s.duplicateFilterDuration = c.getInt(c.getColumnIndexOrThrow("duplicate_filter_duration"));
                s.contentHistoryEnabled = c.getInt(c.getColumnIndexOrThrow("content_history_enabled")) == 1;
                s.onboardingCompleted = c.getInt(c.getColumnIndexOrThrow("onboarding_completed")) == 1;
                s.pauseBetweenMs = c.getInt(c.getColumnIndexOrThrow("pause_between_ms"));
                s.autoVolumeWhenMuted = c.getInt(c.getColumnIndexOrThrow("auto_volume_when_muted")) == 1;
                s.autoVolumeLevel = c.getInt(c.getColumnIndexOrThrow("auto_volume_level"));
                s.announceCalls = c.getInt(c.getColumnIndexOrThrow("announce_calls")) == 1;
                s.announceCallerName = c.getInt(c.getColumnIndexOrThrow("announce_caller_name")) == 1;
                s.onlyWhenLocked = c.getInt(c.getColumnIndexOrThrow("only_when_locked")) == 1;
                s.keepAliveEnabled = c.getInt(c.getColumnIndexOrThrow("keep_alive_enabled")) == 1;
                s.includeAccountName = c.getInt(c.getColumnIndexOrThrow("include_account_name")) == 1;
            }
        }
        return s;
    }

    public synchronized void updateGlobalSettings(GlobalSettings s) {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        ContentValues cv = new ContentValues();
        cv.put("master_enabled", s.masterEnabled ? 1 : 0);
        cv.put("is_paused", s.isPaused ? 1 : 0);
        cv.put("announce_in_silent", s.announceInSilent ? 1 : 0);
        cv.put("announce_in_dnd", s.announceInDnd ? 1 : 0);
        cv.put("default_announcement_mode", s.defaultAnnouncementMode);
        cv.put("speech_language", s.speechLanguage);
        cv.put("speech_voice", s.speechVoice != null ? s.speechVoice : "");
        cv.put("speech_rate", s.speechRate);
        cv.put("speech_pitch", s.speechPitch);
        cv.put("maximum_text_length", s.maximumTextLength);
        cv.put("bluetooth_preference", s.bluetoothPreference);
        cv.put("duplicate_filter_duration", s.duplicateFilterDuration);
        cv.put("content_history_enabled", s.contentHistoryEnabled ? 1 : 0);
        cv.put("onboarding_completed", s.onboardingCompleted ? 1 : 0);
        cv.put("pause_between_ms", s.pauseBetweenMs);
        cv.put("auto_volume_when_muted", s.autoVolumeWhenMuted ? 1 : 0);
        cv.put("auto_volume_level", s.autoVolumeLevel);
        cv.put("announce_calls", s.announceCalls ? 1 : 0);
        cv.put("announce_caller_name", s.announceCallerName ? 1 : 0);
        cv.put("only_when_locked", s.onlyWhenLocked ? 1 : 0);
        cv.put("keep_alive_enabled", s.keepAliveEnabled ? 1 : 0);
        cv.put("include_account_name", s.includeAccountName ? 1 : 0);
        db.update("global_settings", cv, "id = 1", null);
    }

    public synchronized Map<String, AppRule> getAllAppRulesMap() {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        Map<String, AppRule> map = new HashMap<>();
        try (Cursor c = db.rawQuery("SELECT * FROM apps", null)) {
            while (c.moveToNext()) {
                AppRule rule = readAppRule(c);
                map.put(rule.packageName, rule);
            }
        }
        return map;
    }

    public synchronized AppRule getAppRule(String packageName) {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        try (Cursor c = db.rawQuery("SELECT * FROM apps WHERE package_name = ?", new String[]{packageName})) {
            if (c.moveToFirst()) {
                return readAppRule(c);
            }
        }
        return null;
    }

    public synchronized int getEnabledAppCount() {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        try (Cursor c = db.rawQuery("SELECT COUNT(*) FROM apps WHERE is_enabled = 1 AND announcement_mode != 'disabled'", null)) {
            if (c.moveToFirst()) {
                return c.getInt(0);
            }
        }
        return 0;
    }

    public synchronized void upsertAppRule(AppRule rule) {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        ContentValues cv = toContentValues(rule);
        db.insertWithOnConflict("apps", null, cv, SQLiteDatabase.CONFLICT_REPLACE);
    }

    public synchronized void bulkUpsertAppRules(List<AppRule> rules) {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        db.beginTransaction();
        try {
            for (AppRule rule : rules) {
                db.insertWithOnConflict("apps", null, toContentValues(rule), SQLiteDatabase.CONFLICT_REPLACE);
            }
            db.setTransactionSuccessful();
        } finally {
            db.endTransaction();
        }
    }

    private ContentValues toContentValues(AppRule rule) {
        ContentValues cv = new ContentValues();
        cv.put("package_name", rule.packageName);
        cv.put("application_name", rule.applicationName);
        cv.put("is_enabled", rule.isEnabled ? 1 : 0);
        cv.put("announcement_mode", rule.announcementMode);
        cv.put("priority", rule.priority ? 1 : 0);
        cv.put("max_length", rule.maxLength);
        cv.put("excluded_categories", rule.excludedCategories);
        cv.put("speech_rate", rule.speechRate);
        cv.put("speech_pitch", rule.speechPitch);
        cv.put("trigger_mode", rule.triggerMode != null ? rule.triggerMode : "inherit");
        cv.put("updated_at", rule.updatedAt);
        return cv;
    }

    private AppRule readAppRule(Cursor c) {
        return new AppRule(
                c.getString(c.getColumnIndexOrThrow("package_name")),
                c.getString(c.getColumnIndexOrThrow("application_name")),
                c.getInt(c.getColumnIndexOrThrow("is_enabled")) == 1,
                c.getString(c.getColumnIndexOrThrow("announcement_mode")),
                c.getInt(c.getColumnIndexOrThrow("priority")) == 1,
                c.getInt(c.getColumnIndexOrThrow("max_length")),
                c.getString(c.getColumnIndexOrThrow("excluded_categories")),
                c.getDouble(c.getColumnIndexOrThrow("speech_rate")),
                c.getDouble(c.getColumnIndexOrThrow("speech_pitch")),
                c.getString(c.getColumnIndexOrThrow("trigger_mode")),
                c.getLong(c.getColumnIndexOrThrow("updated_at")));
    }

    public synchronized List<ScheduleRule> getSchedules() {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        List<ScheduleRule> list = new ArrayList<>();
        try (Cursor c = db.rawQuery("SELECT * FROM schedules ORDER BY id ASC", null)) {
            while (c.moveToNext()) {
                list.add(new ScheduleRule(
                        c.getLong(c.getColumnIndexOrThrow("id")),
                        c.getString(c.getColumnIndexOrThrow("name")),
                        c.getInt(c.getColumnIndexOrThrow("start_minutes")),
                        c.getInt(c.getColumnIndexOrThrow("end_minutes")),
                        c.getString(c.getColumnIndexOrThrow("days_of_week")),
                        c.getInt(c.getColumnIndexOrThrow("is_enabled")) == 1,
                        c.getString(c.getColumnIndexOrThrow("package_name"))));
            }
        }
        return list;
    }

    public synchronized long saveSchedule(ScheduleRule rule) {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        ContentValues cv = new ContentValues();
        cv.put("name", rule.name);
        cv.put("start_minutes", rule.startMinutes);
        cv.put("end_minutes", rule.endMinutes);
        cv.put("days_of_week", rule.daysOfWeek);
        cv.put("is_enabled", rule.isEnabled ? 1 : 0);
        cv.put("package_name", rule.packageName == null ? "" : rule.packageName);
        if (rule.id > 0) {
            db.update("schedules", cv, "id = ?", new String[]{String.valueOf(rule.id)});
            return rule.id;
        }
        return db.insert("schedules", null, cv);
    }

    public synchronized void deleteSchedule(long id) {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        db.delete("schedules", "id = ?", new String[]{String.valueOf(id)});
    }

    public synchronized long insertHistory(
            String packageName,
            String applicationName,
            long timestamp,
            String announcementMode,
            String status,
            String errorCode,
            String spokenText) {
        GlobalSettings settings = getGlobalSettings();
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        ContentValues cv = new ContentValues();
        cv.put("package_name", packageName);
        cv.put("application_name", applicationName);
        cv.put("timestamp", timestamp);
        cv.put("announcement_mode", announcementMode);
        cv.put("status", status);
        cv.put("error_code", errorCode == null ? "" : errorCode);
        // Privacy requirement: only store spoken content when explicitly enabled.
        if (settings.contentHistoryEnabled && spokenText != null) {
            cv.put("spoken_text", spokenText);
        } else {
            cv.putNull("spoken_text");
        }
        long id = db.insert("announcement_history", null, cv);
        // Keep history bounded to latest 200 entries.
        db.execSQL(
                "DELETE FROM announcement_history WHERE id NOT IN " +
                        "(SELECT id FROM announcement_history ORDER BY timestamp DESC LIMIT 200)");
        return id;
    }

    public synchronized List<AnnouncementRecord> getHistory(int limit) {
        SQLiteDatabase db = dbHelper.getReadableDatabase();
        List<AnnouncementRecord> list = new ArrayList<>();
        try (Cursor c = db.rawQuery(
                "SELECT * FROM announcement_history ORDER BY timestamp DESC LIMIT ?",
                new String[]{String.valueOf(limit)})) {
            while (c.moveToNext()) {
                int spokenIdx = c.getColumnIndexOrThrow("spoken_text");
                list.add(new AnnouncementRecord(
                        c.getLong(c.getColumnIndexOrThrow("id")),
                        c.getString(c.getColumnIndexOrThrow("package_name")),
                        c.getString(c.getColumnIndexOrThrow("application_name")),
                        c.getLong(c.getColumnIndexOrThrow("timestamp")),
                        c.getString(c.getColumnIndexOrThrow("announcement_mode")),
                        c.getString(c.getColumnIndexOrThrow("status")),
                        c.getString(c.getColumnIndexOrThrow("error_code")),
                        c.isNull(spokenIdx) ? null : c.getString(spokenIdx)));
            }
        }
        return list;
    }

    public synchronized void clearHistory() {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        db.delete("announcement_history", null, null);
    }

    public synchronized void clearAllData() {
        SQLiteDatabase db = dbHelper.getWritableDatabase();
        db.delete("announcement_history", null, null);
        db.delete("schedules", null, null);
        db.delete("apps", null, null);
        updateGlobalSettings(new GlobalSettings());
    }
}
