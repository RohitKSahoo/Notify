package com.notify.app.data;

import android.content.Context;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;

/**
 * Local SQLite schema for NotifyVoice settings, per-app rules, schedules, and history.
 */
public class NotifyDbHelper extends SQLiteOpenHelper {
    public static final String DB_NAME = "notify.db";
    private static final int DB_VERSION = 9;

    public NotifyDbHelper(Context context) {
        super(context.getApplicationContext(), DB_NAME, null, DB_VERSION);
    }

    @Override
    public void onCreate(SQLiteDatabase db) {
        db.execSQL(
                "CREATE TABLE apps (" +
                        "package_name TEXT PRIMARY KEY," +
                        "application_name TEXT NOT NULL," +
                        "is_enabled INTEGER NOT NULL DEFAULT 0," +
                        "announcement_mode TEXT NOT NULL DEFAULT 'default'," +
                        "priority INTEGER NOT NULL DEFAULT 0," +
                        "max_length INTEGER NOT NULL DEFAULT 0," +
                        "excluded_categories TEXT NOT NULL DEFAULT ''," +
                        "speech_rate REAL NOT NULL DEFAULT 0.0," +
                        "speech_pitch REAL NOT NULL DEFAULT 0.0," +
                        "trigger_mode TEXT NOT NULL DEFAULT 'inherit'," +
                        "updated_at INTEGER NOT NULL DEFAULT 0" +
                        ")");

        db.execSQL(
                "CREATE TABLE global_settings (" +
                        "id INTEGER PRIMARY KEY CHECK (id = 1)," +
                        "master_enabled INTEGER NOT NULL DEFAULT 1," +
                        "is_paused INTEGER NOT NULL DEFAULT 0," +
                        "announce_in_silent INTEGER NOT NULL DEFAULT 1," +
                        "announce_in_dnd INTEGER NOT NULL DEFAULT 1," +
                        "default_announcement_mode TEXT NOT NULL DEFAULT 'app_title'," +
                        "speech_language TEXT NOT NULL DEFAULT 'en-US'," +
                        "speech_voice TEXT NOT NULL DEFAULT ''," +
                        "speech_rate REAL NOT NULL DEFAULT 1.0," +
                        "speech_pitch REAL NOT NULL DEFAULT 1.0," +
                        "maximum_text_length INTEGER NOT NULL DEFAULT 180," +
                        "bluetooth_preference TEXT NOT NULL DEFAULT 'any'," +
                        "duplicate_filter_duration INTEGER NOT NULL DEFAULT 10," +
                        "content_history_enabled INTEGER NOT NULL DEFAULT 0," +
                        "onboarding_completed INTEGER NOT NULL DEFAULT 0," +
                        "pause_between_ms INTEGER NOT NULL DEFAULT 400," +
                        "auto_volume_when_muted INTEGER NOT NULL DEFAULT 0," +
                        "auto_volume_level INTEGER NOT NULL DEFAULT 50," +
                        "announce_calls INTEGER NOT NULL DEFAULT 0," +
                        "announce_caller_name INTEGER NOT NULL DEFAULT 1," +
                        "only_when_locked INTEGER NOT NULL DEFAULT 1," +
                        "keep_alive_enabled INTEGER NOT NULL DEFAULT 1," +
                        "include_account_name INTEGER NOT NULL DEFAULT 0" +
                        ")");

        db.execSQL("INSERT INTO global_settings (id) VALUES (1)");

        db.execSQL(
                "CREATE TABLE schedules (" +
                        "id INTEGER PRIMARY KEY AUTOINCREMENT," +
                        "name TEXT NOT NULL," +
                        "start_minutes INTEGER NOT NULL," +
                        "end_minutes INTEGER NOT NULL," +
                        "days_of_week TEXT NOT NULL DEFAULT '1,2,3,4,5,6,7'," +
                        "is_enabled INTEGER NOT NULL DEFAULT 1," +
                        "package_name TEXT NOT NULL DEFAULT ''" +
                        ")");

        db.execSQL(
                "CREATE TABLE announcement_history (" +
                        "id INTEGER PRIMARY KEY AUTOINCREMENT," +
                        "package_name TEXT NOT NULL," +
                        "application_name TEXT NOT NULL," +
                        "timestamp INTEGER NOT NULL," +
                        "announcement_mode TEXT NOT NULL," +
                        "status TEXT NOT NULL," +
                        "error_code TEXT NOT NULL DEFAULT ''," +
                        "spoken_text TEXT" +
                        ")");

        db.execSQL("CREATE INDEX idx_history_timestamp ON announcement_history(timestamp DESC)");
    }

    @Override
    public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {
        if (oldVersion < 2) {
            db.execSQL("ALTER TABLE apps ADD COLUMN speech_rate REAL NOT NULL DEFAULT 0.0");
            db.execSQL("ALTER TABLE apps ADD COLUMN speech_pitch REAL NOT NULL DEFAULT 0.0");
            db.execSQL("ALTER TABLE schedules ADD COLUMN package_name TEXT NOT NULL DEFAULT ''");
        }
        if (oldVersion < 3) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN auto_volume_when_muted INTEGER NOT NULL DEFAULT 0");
        }
        if (oldVersion < 4) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN announce_calls INTEGER NOT NULL DEFAULT 0");
            db.execSQL("ALTER TABLE global_settings ADD COLUMN announce_caller_name INTEGER NOT NULL DEFAULT 1");
        }
        if (oldVersion < 5) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN only_when_locked INTEGER NOT NULL DEFAULT 1");
            db.execSQL("ALTER TABLE global_settings ADD COLUMN keep_alive_enabled INTEGER NOT NULL DEFAULT 1");
        }
        if (oldVersion < 6) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN auto_volume_level INTEGER NOT NULL DEFAULT 50");
        }
        if (oldVersion < 7) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN speech_voice TEXT NOT NULL DEFAULT ''");
        }
        if (oldVersion < 8) {
            db.execSQL("ALTER TABLE apps ADD COLUMN trigger_mode TEXT NOT NULL DEFAULT 'inherit'");
        }
        if (oldVersion < 9) {
            db.execSQL("ALTER TABLE global_settings ADD COLUMN include_account_name INTEGER NOT NULL DEFAULT 0");
        }
    }
}
