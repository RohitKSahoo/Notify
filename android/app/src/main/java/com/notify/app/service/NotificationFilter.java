package com.notify.app.service;

import com.notify.app.data.AppRule;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.ScheduleRule;

import java.util.Arrays;
import java.util.Calendar;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Pure filtering, schedule evaluation, deduplication, and speech formatting engine.
 */
public class NotificationFilter {
    private static final int MAX_CACHE_SIZE = 100;
    private static final Set<String> EMAIL_PACKAGES = new HashSet<>(Arrays.asList(
            "com.google.android.gm",
            "com.microsoft.office.outlook",
            "com.yahoo.mobile.client.android.mail",
            "com.samsung.android.email.provider",
            "com.fsck.k9",
            "me.proton.android.mail"
    ));
    private final Map<String, Long> recentFingerprints = new HashMap<>();

    public static class FilterResult {
        public final boolean allowed;
        public final String effectiveMode;
        public final String spokenText;
        public final String rejectReason;

        private FilterResult(boolean allowed, String effectiveMode, String spokenText, String rejectReason) {
            this.allowed = allowed;
            this.effectiveMode = effectiveMode;
            this.spokenText = spokenText;
            this.rejectReason = rejectReason;
        }

        public static FilterResult allow(String mode, String spokenText) {
            return new FilterResult(true, mode, spokenText, "");
        }

        public static FilterResult reject(String mode, String reason) {
            return new FilterResult(false, mode, "", reason);
        }
    }

    public synchronized FilterResult evaluate(
            String selfPackage,
            String packageName,
            String appName,
            String title,
            String text,
            String category,
            GlobalSettings settings,
            AppRule appRule,
            List<ScheduleRule> schedules,
            String ringerMode,
            String dndMode,
            String audioRoute,
            long nowMillis,
            Calendar localCal) {
        return evaluate(
                selfPackage,
                packageName,
                appName,
                title,
                text,
                category,
                settings,
                appRule,
                schedules,
                ringerMode,
                dndMode,
                audioRoute,
                true,
                nowMillis,
                localCal);
    }

    public synchronized FilterResult evaluate(
            String selfPackage,
            String packageName,
            String appName,
            String title,
            String text,
            String category,
            GlobalSettings settings,
            AppRule appRule,
            List<ScheduleRule> schedules,
            String ringerMode,
            String dndMode,
            String audioRoute,
            boolean isDeviceLocked,
            long nowMillis,
            Calendar localCal) {
        return evaluate(
                selfPackage,
                packageName,
                appName,
                title,
                text,
                "",
                category,
                settings,
                appRule,
                schedules,
                ringerMode,
                dndMode,
                audioRoute,
                isDeviceLocked,
                nowMillis,
                localCal);
    }

    public synchronized FilterResult evaluate(
            String selfPackage,
            String packageName,
            String appName,
            String title,
            String text,
            String subject,
            String category,
            GlobalSettings settings,
            AppRule appRule,
            List<ScheduleRule> schedules,
            String ringerMode,
            String dndMode,
            String audioRoute,
            boolean isDeviceLocked,
            long nowMillis,
            Calendar localCal) {
        return evaluate(
                selfPackage,
                packageName,
                appName,
                title,
                text,
                subject,
                "",
                category,
                settings,
                appRule,
                schedules,
                ringerMode,
                dndMode,
                audioRoute,
                isDeviceLocked,
                nowMillis,
                localCal);
    }

    public synchronized FilterResult evaluate(
            String selfPackage,
            String packageName,
            String appName,
            String title,
            String text,
            String subject,
            String accountName,
            String category,
            GlobalSettings settings,
            AppRule appRule,
            List<ScheduleRule> schedules,
            String ringerMode,
            String dndMode,
            String audioRoute,
            boolean isDeviceLocked,
            long nowMillis,
            Calendar localCal) {

        if (!settings.masterEnabled || settings.isPaused) {
            return FilterResult.reject("none", settings.isPaused ? "paused" : "master_disabled");
        }

        if (packageName == null || packageName.isEmpty() || packageName.equals(selfPackage)) {
            return FilterResult.reject("none", "self_or_invalid_package");
        }

        if (appRule == null || !appRule.isEnabled) {
            return FilterResult.reject("none", "app_not_selected");
        }

        String effectiveMode = "default".equals(appRule.announcementMode)
                ? settings.defaultAnnouncementMode
                : appRule.announcementMode;

        if ("disabled".equals(effectiveMode)) {
            return FilterResult.reject("disabled", "app_mode_disabled");
        }

        if (isCategoryExcluded(category, appRule.excludedCategories)) {
            return FilterResult.reject(effectiveMode, "excluded_category");
        }

        String contextReject = evaluateContextGate(
                appRule.triggerMode, settings, ringerMode, dndMode, audioRoute, isDeviceLocked);
        if (!contextReject.isEmpty()) {
            return FilterResult.reject(effectiveMode, contextReject);
        }

        if (!isWithinActiveSchedule(schedules, packageName, localCal)) {
            return FilterResult.reject(effectiveMode, "outside_schedule");
        }

        String safeApp = appName == null || appName.trim().isEmpty() ? packageName : appName.trim();
        String safeTitle = title == null ? "" : title.trim();
        String safeText = sanitizeSensitiveText(text == null ? "" : text.trim());
        String safeSubject = sanitizeSensitiveText(subject == null ? "" : subject.trim());

        if (isNoiseOrReaction(safeTitle, safeText)) {
            return FilterResult.reject(effectiveMode, "noise_or_reaction");
        }

        if (!"app_only".equals(effectiveMode) && safeTitle.isEmpty() && safeText.isEmpty()) {
            return FilterResult.reject(effectiveMode, "empty_content");
        }

        // Deduplication
        if (settings.duplicateFilterDuration > 0) {
            String fingerprint = packageName + "|" + safeTitle + "|" + safeText;
            Long lastSeen = recentFingerprints.get(fingerprint);
            long windowMs = settings.duplicateFilterDuration * 1000L;
            if (lastSeen != null && (nowMillis - lastSeen) < windowMs) {
                return FilterResult.reject(effectiveMode, "duplicate");
            }
            if (recentFingerprints.size() >= MAX_CACHE_SIZE) {
                recentFingerprints.clear();
            }
            recentFingerprints.put(fingerprint, nowMillis);
        }

        int maxLength = appRule.maxLength > 0 ? appRule.maxLength : settings.maximumTextLength;
        String safeAccount = accountName == null ? "" : accountName.trim();
        String effectiveAppName = (settings.includeAccountName && !safeAccount.isEmpty())
                ? safeApp + " on " + safeAccount
                : safeApp;
        String titleWithSubject = buildEffectiveTitle(packageName, effectiveMode, safeTitle, safeSubject);
        String speech = formatSpeech(effectiveMode, effectiveAppName, titleWithSubject, safeText, maxLength);
        if (speech.isEmpty()) {
            return FilterResult.reject(effectiveMode, "empty_speech");
        }

        return FilterResult.allow(effectiveMode, speech);
    }

    /**
     * Evaluates lock-screen, Silent/DND, and external audio output gates using per-app override or global settings.
     */
    public static String evaluateContextGate(
            String triggerMode,
            GlobalSettings settings,
            String ringerMode,
            String dndMode,
            String audioRoute,
            boolean isDeviceLocked) {
        String mode = (triggerMode == null || triggerMode.isEmpty()) ? "inherit" : triggerMode;
        if ("always".equals(mode)) {
            return "";
        }
        if ("headphones_only".equals(mode)) {
            return "speaker".equals(audioRoute) ? "private_audio_required" : "";
        }
        if ("locked_only".equals(mode)) {
            return isDeviceLocked ? "" : "device_unlocked";
        }
        // "inherit": follow global settings
        if ("private_only".equals(settings.bluetoothPreference) && "speaker".equals(audioRoute)) {
            return "private_audio_required";
        }
        if (settings.onlyWhenLocked) {
            return isDeviceLocked ? "" : "device_unlocked";
        }
        if (!"off".equals(dndMode) && !"unknown".equals(dndMode)) {
            if (!settings.announceInDnd) {
                return "dnd_blocked";
            }
        } else if (!"normal".equals(ringerMode)) {
            if (!settings.announceInSilent) {
                return "silent_blocked";
            }
        }
        return "";
    }

    public static boolean isCategoryExcluded(String category, String excludedCsv) {
        if (category == null || category.isEmpty()) return false;
        // Always ignore ongoing transport/progress/service notifications.
        if ("transport".equals(category) || "progress".equals(category) || "service".equals(category)) {
            return true;
        }
        if (excludedCsv == null || excludedCsv.trim().isEmpty()) return false;
        for (String item : excludedCsv.split(",")) {
            if (category.equalsIgnoreCase(item.trim())) {
                return true;
            }
        }
        return false;
    }

    public static boolean isWithinActiveSchedule(List<ScheduleRule> schedules, Calendar cal) {
        return isWithinActiveSchedule(schedules, "", cal);
    }

    public static boolean isWithinActiveSchedule(List<ScheduleRule> schedules, String packageName, Calendar cal) {
        if (schedules == null || schedules.isEmpty()) return true;

        // If the app has any enabled per-app schedules, evaluate only those; otherwise evaluate global schedules.
        boolean hasAppSchedules = false;
        if (packageName != null && !packageName.isEmpty()) {
            for (ScheduleRule rule : schedules) {
                if (rule.isEnabled && packageName.equals(rule.packageName)) {
                    hasAppSchedules = true;
                    break;
                }
            }
        }

        boolean hasAnyEnabled = false;
        int currentMinutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE);
        int dayOfWeek = cal.get(Calendar.DAY_OF_WEEK); // 1=Sun..7=Sat

        for (ScheduleRule rule : schedules) {
            if (!rule.isEnabled) continue;
            boolean isAppMatch = hasAppSchedules
                    ? packageName.equals(rule.packageName)
                    : (rule.packageName == null || rule.packageName.isEmpty());
            if (!isAppMatch) continue;

            hasAnyEnabled = true;
            if (!containsDay(rule.daysOfWeek, dayOfWeek)) continue;

            if (rule.startMinutes <= rule.endMinutes) {
                if (currentMinutes >= rule.startMinutes && currentMinutes <= rule.endMinutes) {
                    return true;
                }
            } else {
                // Crosses midnight (e.g., 22:00 to 07:00)
                if (currentMinutes >= rule.startMinutes || currentMinutes <= rule.endMinutes) {
                    return true;
                }
            }
        }
        return !hasAnyEnabled;
    }

    private static boolean containsDay(String daysCsv, int dayOfWeek) {
        if (daysCsv == null || daysCsv.trim().isEmpty()) return true;
        String target = String.valueOf(dayOfWeek);
        for (String part : daysCsv.split(",")) {
            if (target.equals(part.trim())) return true;
        }
        return false;
    }

    public static String formatSpeech(String mode, String appName, String title, String text, int maxLength) {
        String raw;
        switch (mode) {
            case "app_only":
                raw = "You have received a notification from " + appName + ".";
                break;
            case "app_title":
                if (!title.isEmpty()) {
                    raw = appName + " notification. " + title;
                } else {
                    raw = "You have received a notification from " + appName + ".";
                }
                break;
            case "full":
                StringBuilder sb = new StringBuilder(appName);
                if (!title.isEmpty()) {
                    sb.append(". ").append(title);
                }
                if (!text.isEmpty() && !text.equals(title)) {
                    sb.append(". ").append(text);
                }
                raw = sb.toString();
                break;
            default:
                raw = "";
        }
        if (maxLength > 0 && raw.length() > maxLength) {
            return raw.substring(0, Math.max(1, maxLength - 3)).trim() + "...";
        }
        return raw;
    }

    static String buildEffectiveTitle(String packageName, String mode, String title, String subject) {
        if (!"app_title".equals(mode) || !isEmailPackage(packageName) || subject.isEmpty()) {
            return title;
        }
        if (title.isEmpty()) {
            return subject;
        }
        if (subject.equalsIgnoreCase(title)) {
            return title;
        }
        return title + ". " + subject;
    }

    static boolean isEmailPackage(String packageName) {
        return packageName != null && EMAIL_PACKAGES.contains(packageName);
    }

    static String sanitizeSensitiveText(String text) {
        if (text == null || text.isEmpty()) return "";
        String lower = text.toLowerCase(Locale.ROOT);
        if (lower.equals("sensitive notification content hidden")
                || lower.equals("contents hidden")
                || lower.equals("content hidden")) {
            return "";
        }
        return text;
    }

    static boolean isNoiseOrReaction(String title, String text) {
        String combined = ((title == null ? "" : title) + " " + (text == null ? "" : text))
                .trim()
                .toLowerCase(Locale.ROOT);
        if (combined.isEmpty()) return false;
        if (combined.contains("checking for new messages")
                || combined.contains("backup in progress")
                || combined.contains("finishing backup")
                || combined.contains("backup paused")
                || combined.contains("waiting for network")
                || combined.equals("updating...")
                || combined.contains("updating messages")) {
            return true;
        }
        String safeText = text == null ? "" : text.trim().toLowerCase(Locale.ROOT);
        if (safeText.startsWith("reacted ") && safeText.contains(" to ")) {
            return true;
        }
        return safeText.equals("this message was deleted")
                || safeText.equals("you deleted this message")
                || safeText.equals("message deleted");
    }
}
