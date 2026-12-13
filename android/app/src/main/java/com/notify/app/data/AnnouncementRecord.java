package com.notify.app.data;

import java.util.HashMap;
import java.util.Map;

/**
 * Local announcement history entry. Spoken text is only stored when contentHistoryEnabled is true.
 */
public class AnnouncementRecord {
    public long id;
    public String packageName;
    public String applicationName;
    public long timestamp;
    public String announcementMode;
    public String status; // spoken, filtered, failed, skipped
    public String errorCode;
    public String spokenText; // nullable

    public AnnouncementRecord(
            long id,
            String packageName,
            String applicationName,
            long timestamp,
            String announcementMode,
            String status,
            String errorCode,
            String spokenText) {
        this.id = id;
        this.packageName = packageName;
        this.applicationName = applicationName;
        this.timestamp = timestamp;
        this.announcementMode = announcementMode;
        this.status = status;
        this.errorCode = errorCode == null ? "" : errorCode;
        this.spokenText = spokenText;
    }

    public Map<String, Object> toMap() {
        Map<String, Object> map = new HashMap<>();
        map.put("id", id);
        map.put("packageName", packageName);
        map.put("applicationName", applicationName);
        map.put("timestamp", timestamp);
        map.put("announcementMode", announcementMode);
        map.put("status", status);
        map.put("errorCode", errorCode);
        if (spokenText != null) {
            map.put("spokenText", spokenText);
        }
        return map;
    }
}
