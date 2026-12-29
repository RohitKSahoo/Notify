package com.notify.app.data;

import java.util.HashMap;
import java.util.Map;

/**
 * Global NotifyVoice configuration persisted in SQLite.
 */
public class GlobalSettings {
    public boolean masterEnabled = true;
    public boolean isPaused = false;
    public boolean announceInSilent = true;
    public boolean announceInDnd = true;
    public String defaultAnnouncementMode = "app_title"; // app_only, app_title, full
    public String speechLanguage = "en-US";
    public String speechVoice = "";
    public double speechRate = 1.0;
    public double speechPitch = 1.0;
    public int maximumTextLength = 180;
    public String bluetoothPreference = "any"; // any, prefer_bluetooth, private_only
    public int duplicateFilterDuration = 10; // seconds
    public boolean contentHistoryEnabled = false;
    public boolean onboardingCompleted = false;
    public int pauseBetweenMs = 400;
    public boolean autoVolumeWhenMuted = false;
    public int autoVolumeLevel = 50;
    public boolean announceCalls = false;
    public boolean announceCallerName = true;
    public boolean onlyWhenLocked = true;
    public boolean keepAliveEnabled = true;
    public boolean includeAccountName = false;

    public Map<String, Object> toMap() {
        Map<String, Object> map = new HashMap<>();
        map.put("masterEnabled", masterEnabled);
        map.put("isPaused", isPaused);
        map.put("announceInSilent", announceInSilent);
        map.put("announceInDnd", announceInDnd);
        map.put("defaultAnnouncementMode", defaultAnnouncementMode);
        map.put("speechLanguage", speechLanguage);
        map.put("speechVoice", speechVoice);
        map.put("speechRate", speechRate);
        map.put("speechPitch", speechPitch);
        map.put("maximumTextLength", maximumTextLength);
        map.put("bluetoothPreference", bluetoothPreference);
        map.put("duplicateFilterDuration", duplicateFilterDuration);
        map.put("contentHistoryEnabled", contentHistoryEnabled);
        map.put("onboardingCompleted", onboardingCompleted);
        map.put("pauseBetweenMs", pauseBetweenMs);
        map.put("autoVolumeWhenMuted", autoVolumeWhenMuted);
        map.put("autoVolumeLevel", autoVolumeLevel);
        map.put("announceCalls", announceCalls);
        map.put("announceCallerName", announceCallerName);
        map.put("onlyWhenLocked", onlyWhenLocked);
        map.put("keepAliveEnabled", keepAliveEnabled);
        map.put("includeAccountName", includeAccountName);
        return map;
    }

    public static GlobalSettings fromMap(Map<String, Object> map) {
        GlobalSettings s = new GlobalSettings();
        if (map.containsKey("masterEnabled")) s.masterEnabled = Boolean.TRUE.equals(map.get("masterEnabled"));
        if (map.containsKey("isPaused")) s.isPaused = Boolean.TRUE.equals(map.get("isPaused"));
        if (map.containsKey("announceInSilent")) s.announceInSilent = Boolean.TRUE.equals(map.get("announceInSilent"));
        if (map.containsKey("announceInDnd")) s.announceInDnd = Boolean.TRUE.equals(map.get("announceInDnd"));
        if (map.get("defaultAnnouncementMode") instanceof String) {
            s.defaultAnnouncementMode = (String) map.get("defaultAnnouncementMode");
        }
        if (map.get("speechLanguage") instanceof String) {
            s.speechLanguage = (String) map.get("speechLanguage");
        }
        if (map.get("speechVoice") instanceof String) {
            s.speechVoice = (String) map.get("speechVoice");
        }
        if (map.get("speechRate") instanceof Number) {
            s.speechRate = ((Number) map.get("speechRate")).doubleValue();
        }
        if (map.get("speechPitch") instanceof Number) {
            s.speechPitch = ((Number) map.get("speechPitch")).doubleValue();
        }
        if (map.get("maximumTextLength") instanceof Number) {
            s.maximumTextLength = ((Number) map.get("maximumTextLength")).intValue();
        }
        if (map.get("bluetoothPreference") instanceof String) {
            s.bluetoothPreference = (String) map.get("bluetoothPreference");
        }
        if (map.get("duplicateFilterDuration") instanceof Number) {
            s.duplicateFilterDuration = ((Number) map.get("duplicateFilterDuration")).intValue();
        }
        if (map.containsKey("contentHistoryEnabled")) {
            s.contentHistoryEnabled = Boolean.TRUE.equals(map.get("contentHistoryEnabled"));
        }
        if (map.containsKey("onboardingCompleted")) {
            s.onboardingCompleted = Boolean.TRUE.equals(map.get("onboardingCompleted"));
        }
        if (map.get("pauseBetweenMs") instanceof Number) {
            s.pauseBetweenMs = ((Number) map.get("pauseBetweenMs")).intValue();
        }
        if (map.containsKey("autoVolumeWhenMuted")) {
            s.autoVolumeWhenMuted = Boolean.TRUE.equals(map.get("autoVolumeWhenMuted"));
        }
        if (map.get("autoVolumeLevel") instanceof Number) {
            int level = ((Number) map.get("autoVolumeLevel")).intValue();
            s.autoVolumeLevel = Math.max(10, Math.min(100, level));
        }
        if (map.containsKey("announceCalls")) {
            s.announceCalls = Boolean.TRUE.equals(map.get("announceCalls"));
        }
        if (map.containsKey("announceCallerName")) {
            s.announceCallerName = Boolean.TRUE.equals(map.get("announceCallerName"));
        }
        if (map.containsKey("onlyWhenLocked")) {
            s.onlyWhenLocked = Boolean.TRUE.equals(map.get("onlyWhenLocked"));
        }
        if (map.containsKey("keepAliveEnabled")) {
            s.keepAliveEnabled = Boolean.TRUE.equals(map.get("keepAliveEnabled"));
        }
        if (map.containsKey("includeAccountName")) {
            s.includeAccountName = Boolean.TRUE.equals(map.get("includeAccountName"));
        }
        return s;
    }
}
