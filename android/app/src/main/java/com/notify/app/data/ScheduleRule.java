package com.notify.app.data;

import java.util.HashMap;
import java.util.Map;

/**
 * Active-window schedule rule evaluated in device local time.
 * When packageName is empty, the schedule applies globally; otherwise it applies to that app.
 */
public class ScheduleRule {
    public long id;
    public String name;
    public int startMinutes; // 0..1439
    public int endMinutes;   // 0..1439 (may be < startMinutes when crossing midnight)
    public String daysOfWeek; // comma-separated Calendar.DAY_OF_WEEK (1=Sun..7=Sat)
    public boolean isEnabled;
    public String packageName;

    public ScheduleRule(long id, String name, int startMinutes, int endMinutes, String daysOfWeek, boolean isEnabled) {
        this(id, name, startMinutes, endMinutes, daysOfWeek, isEnabled, "");
    }

    public ScheduleRule(long id, String name, int startMinutes, int endMinutes, String daysOfWeek, boolean isEnabled, String packageName) {
        this.id = id;
        this.name = name;
        this.startMinutes = startMinutes;
        this.endMinutes = endMinutes;
        this.daysOfWeek = daysOfWeek == null ? "1,2,3,4,5,6,7" : daysOfWeek;
        this.isEnabled = isEnabled;
        this.packageName = packageName == null ? "" : packageName;
    }

    public Map<String, Object> toMap() {
        Map<String, Object> map = new HashMap<>();
        map.put("id", id);
        map.put("name", name);
        map.put("startMinutes", startMinutes);
        map.put("endMinutes", endMinutes);
        map.put("daysOfWeek", daysOfWeek);
        map.put("isEnabled", isEnabled);
        map.put("packageName", packageName);
        return map;
    }
}
