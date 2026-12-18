package com.notify.app.service;

import android.app.Notification;
import android.content.ComponentName;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.service.notification.NotificationListenerService;
import android.service.notification.StatusBarNotification;

import com.notify.app.data.AppRule;
import com.notify.app.data.DiagnosticsStore;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;
import com.notify.app.data.ScheduleRule;

import java.util.Arrays;
import java.util.Calendar;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Background NotificationListenerService that runs independently of the Flutter UI.
 */
public class NotifyListenerService extends NotificationListenerService {
    private static final Set<String> DIALER_PACKAGES = new HashSet<>(Arrays.asList(
            "com.google.android.dialer",
            "com.android.dialer",
            "com.android.incallui",
            "com.samsung.android.incallui",
            "com.android.server.telecom"
    ));

    private final NotificationFilter filter = new NotificationFilter();
    private final Set<String> activeCallKeys = Collections.synchronizedSet(new HashSet<>());

    @Override
    public void onNotificationPosted(StatusBarNotification sbn) {
        if (sbn == null || sbn.getNotification() == null) return;

        Notification notification = sbn.getNotification();
        if ((notification.flags & Notification.FLAG_GROUP_SUMMARY) != 0) {
            return;
        }

        boolean isCallCategory = isCallNotification(notification);
        if (!isCallCategory && (notification.flags & Notification.FLAG_ONGOING_EVENT) != 0) {
            return;
        }

        String packageName = sbn.getPackageName();
        NotifyRepository repo = NotifyRepository.getInstance(this);
        GlobalSettings settings = repo.getGlobalSettings();

        if (isCallCategory) {
            handleVoipCallNotification(sbn, notification, packageName, repo, settings);
            return;
        }

        // Never speak normal notifications over an active phone/VoIP call.
        if (DeviceStateHelper.isInActiveCall(this)) {
            return;
        }

        DiagnosticsStore.increment(this, "detected");
        AppRule appRule = repo.getAppRule(packageName);
        List<ScheduleRule> schedules = repo.getSchedules();

        String appName = resolveAppName(packageName, appRule);
        NotificationContentExtractor.ExtractedContent extracted =
                NotificationContentExtractor.extract(notification.extras);
        if (extracted.isSelfOnly) {
            return;
        }
        String category = notification.category == null ? "" : notification.category;

        String ringerMode = DeviceStateHelper.getRingerMode(this);
        String dndMode = DeviceStateHelper.getDndMode(this);
        String audioRoute = DeviceStateHelper.getCurrentAudioRoute(this);
        boolean isLocked = DeviceStateHelper.isDeviceLocked(this);

        NotificationFilter.FilterResult result = filter.evaluate(
                getPackageName(),
                packageName,
                appName,
                extracted.title,
                extracted.text,
                extracted.subject,
                category,
                settings,
                appRule,
                schedules,
                ringerMode,
                dndMode,
                audioRoute,
                isLocked,
                System.currentTimeMillis(),
                Calendar.getInstance());

        if (!result.allowed) {
            DiagnosticsStore.increment(this, "filtered");
            if (appRule != null && appRule.isEnabled) {
                repo.insertHistory(
                        packageName,
                        appName,
                        System.currentTimeMillis(),
                        result.effectiveMode,
                        "filtered",
                        result.rejectReason,
                        null);
            }
            return;
        }

        AnnouncementQueueManager.getInstance(this).enqueue(
                new AnnouncementQueueManager.QueueItem(
                        sbn.getKey(),
                        packageName,
                        appName,
                        result.effectiveMode,
                        result.spokenText,
                        appRule.priority,
                        true,
                        appRule.speechRate,
                        appRule.speechPitch));
    }

    private void handleVoipCallNotification(
            StatusBarNotification sbn,
            Notification notification,
            String packageName,
            NotifyRepository repo,
            GlobalSettings settings) {
        if (!settings.masterEnabled || settings.isPaused || !settings.announceCalls) {
            return;
        }
        // Avoid double-announcing cellular calls when CallScreeningService handles them.
        if (DIALER_PACKAGES.contains(packageName) && DeviceStateHelper.hasCallScreeningRole(this)) {
            return;
        }
        String key = sbn.getKey();
        NotificationContentExtractor.CallInfo callInfo =
                NotificationContentExtractor.extractCallInfo(notification);
        if (callInfo.callType == 2 || isOngoingCallOnlyActions(notification)) {
            // CALL_TYPE_ONGOING or Hang-up-only actions: user answered the VoIP call.
            activeCallKeys.remove(key);
            AnnouncementQueueManager.getInstance(this).stopByNotificationKey(key);
            return;
        }
        if (activeCallKeys.contains(key)) {
            return;
        }

        DiagnosticsStore.increment(this, "detected");
        String appName = resolveAppName(packageName, repo.getAppRule(packageName));

        String ringerMode = DeviceStateHelper.getRingerMode(this);
        String dndMode = DeviceStateHelper.getDndMode(this);
        String audioRoute = DeviceStateHelper.getCurrentAudioRoute(this);
        boolean isLocked = DeviceStateHelper.isDeviceLocked(this);
        String rejectReason = "";
        if (settings.onlyWhenLocked) {
            if (!isLocked) rejectReason = "device_unlocked";
        } else {
            if (!"off".equals(dndMode) && !"unknown".equals(dndMode) && !settings.announceInDnd) {
                rejectReason = "dnd_blocked";
            } else if ("off".equals(dndMode) && !"normal".equals(ringerMode) && !settings.announceInSilent) {
                rejectReason = "silent_blocked";
            }
        }
        if (rejectReason.isEmpty()
                && "private_only".equals(settings.bluetoothPreference)
                && "speaker".equals(audioRoute)) {
            rejectReason = "private_audio_required";
        }
        if (rejectReason.isEmpty()
                && !NotificationFilter.isWithinActiveSchedule(repo.getSchedules(), "", Calendar.getInstance())) {
            rejectReason = "outside_schedule";
        }
        if (!rejectReason.isEmpty()) {
            DiagnosticsStore.increment(this, "filtered");
            repo.insertHistory(
                    packageName,
                    appName,
                    System.currentTimeMillis(),
                    "call",
                    "filtered",
                    rejectReason,
                    null);
            return;
        }

        if (!activeCallKeys.add(key)) {
            return;
        }

        String spokenText = formatVoipCallAnnouncement(
                appName,
                settings.announceCallerName,
                callInfo.callerName,
                callInfo.isVideo);

        AnnouncementQueueManager.getInstance(this).enqueue(
                new AnnouncementQueueManager.QueueItem(
                        key,
                        packageName,
                        appName,
                        "call",
                        spokenText,
                        true,
                        true,
                        0.0,
                        0.0,
                        true));
    }

    private static boolean isCallNotification(Notification notification) {
        if (Notification.CATEGORY_CALL.equals(notification.category)) {
            return true;
        }
        if (notification.extras != null) {
            String template = notification.extras.getString(Notification.EXTRA_TEMPLATE);
            if (template != null && template.contains("CallStyle")) {
                return true;
            }
            if (notification.extras.containsKey("android.callType")) {
                return true;
            }
        }
        return hasIncomingCallActions(notification);
    }

    private static boolean hasIncomingCallActions(Notification notification) {
        if (notification.actions == null || notification.actions.length < 2) {
            return false;
        }
        boolean hasAnswer = false;
        boolean hasDecline = false;
        for (Notification.Action action : notification.actions) {
            if (action == null || action.title == null) continue;
            String t = action.title.toString().toLowerCase(java.util.Locale.ROOT);
            if (t.contains("answer") || t.contains("accept") || t.contains("join")) {
                hasAnswer = true;
            } else if (t.contains("decline") || t.contains("reject") || t.contains("ignore") || t.contains("dismiss")) {
                hasDecline = true;
            }
        }
        return hasAnswer && hasDecline;
    }

    private static boolean isOngoingCallOnlyActions(Notification notification) {
        if (notification.actions == null || notification.actions.length == 0) {
            return false;
        }
        boolean hasAnswer = false;
        boolean hasHangUp = false;
        for (Notification.Action action : notification.actions) {
            if (action == null || action.title == null) continue;
            String t = action.title.toString().toLowerCase(java.util.Locale.ROOT);
            if (t.contains("answer") || t.contains("accept")) {
                hasAnswer = true;
            } else if (t.contains("hang up") || t.contains("end call") || t.contains("leave")) {
                hasHangUp = true;
            }
        }
        return hasHangUp && !hasAnswer;
    }

    public static String formatVoipCallAnnouncement(
            String appName,
            boolean includeCallerName,
            String callerName) {
        return formatVoipCallAnnouncement(appName, includeCallerName, callerName, false);
    }

    public static String formatVoipCallAnnouncement(
            String appName,
            boolean includeCallerName,
            String callerName,
            boolean isVideo) {
        String safeApp = appName == null || appName.trim().isEmpty() ? "App" : appName.trim();
        String safeCaller = callerName == null ? "" : callerName.trim();
        String callKind = isVideo ? " video call" : " audio call";
        if (!includeCallerName || safeCaller.isEmpty()) {
            return "Incoming " + safeApp + callKind + ".";
        }
        return "Incoming " + safeApp + callKind + " from " + safeCaller + ".";
    }

    @Override
    public void onNotificationRemoved(StatusBarNotification sbn) {
        if (sbn == null) return;
        String key = sbn.getKey();
        activeCallKeys.remove(key);
        AnnouncementQueueManager.getInstance(this).stopByNotificationKey(key);
    }

    @Override
    public void onListenerConnected() {
        NotifyKeepAliveService.syncWithSettings(this);
    }

    @Override
    public void onListenerDisconnected() {
        requestRebind(new ComponentName(this, NotifyListenerService.class));
    }

    private String resolveAppName(String packageName, AppRule appRule) {
        if (appRule != null && appRule.applicationName != null && !appRule.applicationName.isEmpty()) {
            return appRule.applicationName;
        }
        try {
            PackageManager pm = getPackageManager();
            ApplicationInfo info = pm.getApplicationInfo(packageName, 0);
            CharSequence label = pm.getApplicationLabel(info);
            if (label != null && label.length() > 0) {
                return label.toString();
            }
        } catch (PackageManager.NameNotFoundException ignored) {
        }
        return packageName;
    }
}
