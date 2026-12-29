package com.notify.app.data;

import java.util.HashMap;
import java.util.Map;

/**
 * Per-application announcement rule persisted in SQLite.
 */
public class AppRule {
    public String packageName;
    public String applicationName;
    public boolean isEnabled;
    public String announcementMode; // default, app_only, app_title, full, disabled
    public boolean priority;
    public int maxLength; // 0 means inherit global maximum_text_length
    public String excludedCategories; // comma-separated notification categories
    public double speechRate; // 0.0 means inherit global speech_rate
    public double speechPitch; // 0.0 means inherit global speech_pitch
    public String triggerMode; // inherit, headphones_only, locked_only, always
    public long updatedAt;

    public AppRule(
            String packageName,
            String applicationName,
            boolean isEnabled,
            String announcementMode,
            boolean priority,
            int maxLength,
            String excludedCategories,
            long updatedAt) {
        this(packageName, applicationName, isEnabled, announcementMode, priority,
                maxLength, excludedCategories, 0.0, 0.0, updatedAt);
    }

    public AppRule(
            String packageName,
            String applicationName,
            boolean isEnabled,
            String announcementMode,
            boolean priority,
            int maxLength,
            String excludedCategories,
            double speechRate,
            double speechPitch,
            long updatedAt) {
        this(packageName, applicationName, isEnabled, announcementMode, priority,
                maxLength, excludedCategories, speechRate, speechPitch, "inherit", updatedAt);
    }

    public AppRule(
            String packageName,
            String applicationName,
            boolean isEnabled,
            String announcementMode,
            boolean priority,
            int maxLength,
            String excludedCategories,
            double speechRate,
            double speechPitch,
            String triggerMode,
            long updatedAt) {
        this.packageName = packageName;
        this.applicationName = applicationName;
        this.isEnabled = isEnabled;
        this.announcementMode = announcementMode;
        this.priority = priority;
        this.maxLength = maxLength;
        this.excludedCategories = excludedCategories == null ? "" : excludedCategories;
        this.speechRate = speechRate;
        this.speechPitch = speechPitch;
        this.triggerMode = (triggerMode == null || triggerMode.isEmpty()) ? "inherit" : triggerMode;
        this.updatedAt = updatedAt;
    }

    public Map<String, Object> toMap() {
        Map<String, Object> map = new HashMap<>();
        map.put("packageName", packageName);
        map.put("applicationName", applicationName);
        map.put("isEnabled", isEnabled);
        map.put("announcementMode", announcementMode);
        map.put("priority", priority);
        map.put("maxLength", maxLength);
        map.put("excludedCategories", excludedCategories);
        map.put("speechRate", speechRate);
        map.put("speechPitch", speechPitch);
        map.put("triggerMode", triggerMode);
        map.put("updatedAt", updatedAt);
        return map;
    }
}
