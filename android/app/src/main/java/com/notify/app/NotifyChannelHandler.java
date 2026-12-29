package com.notify.app;

import android.Manifest;
import android.app.Activity;
import android.app.role.RoleManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.Base64;

import androidx.annotation.NonNull;
import androidx.core.content.FileProvider;

import com.notify.app.data.AnnouncementRecord;
import com.notify.app.data.AppRule;
import com.notify.app.data.DiagnosticsStore;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;
import com.notify.app.data.ScheduleRule;
import com.notify.app.service.AnnouncementQueueManager;
import com.notify.app.service.DeviceStateHelper;
import com.notify.app.service.NotifyKeepAliveService;
import com.notify.app.service.NotifyTileService;
import com.notify.app.service.UpdateCheckJobService;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * Bridges Flutter UI commands and live native events with SQLite and Android services.
 */
public class NotifyChannelHandler implements MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private static final String METHOD_CHANNEL = "com.notify/methods";
    private static final String EVENT_CHANNEL = "com.notify/events";

    private final Activity activity;
    private final Context context;
    private final NotifyRepository repository;
    private final AnnouncementQueueManager queueManager;
    private final ExecutorService executor = Executors.newSingleThreadExecutor();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final Map<String, String> iconCache = new ConcurrentHashMap<>();
    private volatile boolean pendingUpdateTrigger = false;
    private EventChannel.EventSink eventSink;

    public NotifyChannelHandler(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        this.context = activity.getApplicationContext();
        this.repository = NotifyRepository.getInstance(this.context);
        this.queueManager = AnnouncementQueueManager.getInstance(this.context);

        new MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(this);
        new EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(this);
        NotifyKeepAliveService.syncWithSettings(this.context);
        UpdateCheckJobService.schedule(this.context);
    }

    public void setPendingUpdateTrigger(boolean pending) {
        this.pendingUpdateTrigger = pending;
    }

    public void emitUpdateTrigger() {
        EventChannel.EventSink sink = this.eventSink;
        if (sink == null) {
            this.pendingUpdateTrigger = true;
            return;
        }
        Map<String, Object> event = new HashMap<>();
        event.put("type", "open_update_dialog");
        mainHandler.post(() -> {
            EventChannel.EventSink current = this.eventSink;
            if (current != null) {
                current.success(event);
            }
        });
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        this.eventSink = events;
        queueManager.setEventListener(event -> {
            if (this.eventSink != null) {
                this.eventSink.success(event);
            }
        });
    }

    @Override
    public void onCancel(Object arguments) {
        this.eventSink = null;
        queueManager.setEventListener(null);
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "getSystemStatus":
                result.success(buildSystemStatus());
                break;

            case "openNotificationListenerSettings":
                openSettingsIntent(new Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS));
                result.success(true);
                break;

            case "openDndPolicySettings":
                openSettingsIntent(new Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS));
                result.success(true);
                break;

            case "openBatteryOptimizationSettings": {
                Intent intent = new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
                intent.setData(Uri.parse("package:" + context.getPackageName()));
                openSettingsIntent(intent);
                result.success(true);
                break;
            }

            case "openOemAutostartSettings": {
                for (Intent intent : DeviceStateHelper.getOemAutostartIntents(context)) {
                    try {
                        context.startActivity(intent);
                        break;
                    } catch (Exception ignored) {
                    }
                }
                result.success(true);
                break;
            }

            case "openUrl": {
                String url = call.argument("url");
                if (url != null && !url.isEmpty()) {
                    Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
                    openSettingsIntent(intent);
                }
                result.success(true);
                break;
            }

            case "consumeDashboardIntro": {
                SharedPreferences prefs = context.getSharedPreferences("notify_ui_prefs", Context.MODE_PRIVATE);
                boolean played = prefs.getBoolean("dashboard_intro_played", false);
                if (!played) {
                    prefs.edit().putBoolean("dashboard_intro_played", true).apply();
                }
                result.success(!played);
                break;
            }

            case "getInstalledApplications":
                executor.execute(() -> {
                    List<Map<String, Object>> apps = loadInstalledApplications();
                    mainHandler.post(() -> result.success(apps));
                });
                break;

            case "updateAppConfig": {
                Map<String, Object> args = call.arguments();
                if (args == null) {
                    result.error("INVALID_ARGS", "Expected app config map", null);
                    return;
                }
                AppRule rule = appRuleFromMap(args);
                repository.upsertAppRule(rule);
                result.success(true);
                break;
            }

            case "bulkUpdateApps": {
                List<Map<String, Object>> list = call.arguments();
                if (list == null) {
                    result.error("INVALID_ARGS", "Expected list of app configs", null);
                    return;
                }
                List<AppRule> rules = new ArrayList<>();
                for (Map<String, Object> item : list) {
                    rules.add(appRuleFromMap(item));
                }
                repository.bulkUpsertAppRules(rules);
                result.success(true);
                break;
            }

            case "getGlobalSettings":
                result.success(repository.getGlobalSettings().toMap());
                break;

            case "updateGlobalSettings": {
                Map<String, Object> args = call.arguments();
                if (args == null) {
                    result.error("INVALID_ARGS", "Expected settings map", null);
                    return;
                }
                repository.updateGlobalSettings(GlobalSettings.fromMap(args));
                NotifyKeepAliveService.syncWithSettings(context);
                NotifyTileService.requestTileSync(context);
                result.success(true);
                break;
            }

            case "getSchedules": {
                List<Map<String, Object>> out = new ArrayList<>();
                for (ScheduleRule s : repository.getSchedules()) {
                    out.add(s.toMap());
                }
                result.success(out);
                break;
            }

            case "saveSchedule": {
                Map<String, Object> args = call.arguments();
                if (args == null) {
                    result.error("INVALID_ARGS", "Expected schedule map", null);
                    return;
                }
                long id = args.get("id") instanceof Number ? ((Number) args.get("id")).longValue() : 0L;
                String name = (String) args.get("name");
                int start = ((Number) args.get("startMinutes")).intValue();
                int end = ((Number) args.get("endMinutes")).intValue();
                String days = (String) args.get("daysOfWeek");
                boolean enabled = Boolean.TRUE.equals(args.get("isEnabled"));
                String pkgName = args.get("packageName") instanceof String
                        ? (String) args.get("packageName")
                        : "";
                long savedId = repository.saveSchedule(
                        new ScheduleRule(id, name, start, end, days, enabled, pkgName));
                result.success(savedId);
                break;
            }

            case "deleteSchedule": {
                Number id = call.arguments();
                if (id != null) {
                    repository.deleteSchedule(id.longValue());
                }
                result.success(true);
                break;
            }

            case "getAnnouncementHistory": {
                Integer limit = call.argument("limit");
                List<Map<String, Object>> out = new ArrayList<>();
                for (AnnouncementRecord rec : repository.getHistory(limit == null ? 100 : limit)) {
                    out.add(rec.toMap());
                }
                result.success(out);
                break;
            }

            case "clearAnnouncementHistory":
                repository.clearHistory();
                result.success(true);
                break;

            case "clearAllData":
                repository.clearAllData();
                DiagnosticsStore.clear(context);
                result.success(true);
                break;

            case "testAnnouncement": {
                String text = call.argument("text");
                queueManager.speakTest(text);
                result.success(true);
                break;
            }

            case "stopAnnouncement":
                queueManager.stopCurrent();
                result.success(true);
                break;

            case "clearQueue":
                queueManager.clearQueue();
                result.success(true);
                break;

            case "getAvailableLanguages":
                result.success(queueManager.getAvailableLanguages());
                break;

            case "getAvailableVoices": {
                String language = call.argument("language");
                result.success(queueManager.getAvailableVoices(language));
                break;
            }

            case "getUpdatePrefs": {
                SharedPreferences prefs = context.getSharedPreferences("notify_updater_prefs", Context.MODE_PRIVATE);
                Map<String, Object> out = new HashMap<>();
                out.put("versionName", resolveAppVersion());
                out.put("supportedAbis", Arrays.asList(Build.SUPPORTED_ABIS));
                out.put("cacheDir", context.getCacheDir().getAbsolutePath());
                out.put("etag", prefs.getString("etag", ""));
                out.put("lastCheckedAt", prefs.getLong("lastCheckedAt", 0L));
                out.put("cachedJson", prefs.getString("cachedJson", ""));
                out.put("skippedVersion", prefs.getString("skippedVersion", ""));
                result.success(out);
                break;
            }

            case "saveUpdatePrefs": {
                SharedPreferences.Editor editor = context
                        .getSharedPreferences("notify_updater_prefs", Context.MODE_PRIVATE)
                        .edit();
                if (call.hasArgument("etag")) {
                    String etag = call.argument("etag");
                    editor.putString("etag", etag == null ? "" : etag);
                }
                if (call.hasArgument("lastCheckedAt")) {
                    Number ts = call.argument("lastCheckedAt");
                    editor.putLong("lastCheckedAt", ts == null ? 0L : ts.longValue());
                }
                if (call.hasArgument("cachedJson")) {
                    String json = call.argument("cachedJson");
                    editor.putString("cachedJson", json == null ? "" : json);
                }
                if (call.hasArgument("skippedVersion")) {
                    String skipped = call.argument("skippedVersion");
                    editor.putString("skippedVersion", skipped == null ? "" : skipped);
                }
                editor.apply();
                result.success(true);
                break;
            }

            case "canRequestPackageInstalls":
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    result.success(context.getPackageManager().canRequestPackageInstalls());
                } else {
                    result.success(true);
                }
                break;

            case "requestInstallPermission":
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    Intent intent = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES);
                    intent.setData(Uri.parse("package:" + context.getPackageName()));
                    openSettingsIntent(intent);
                }
                result.success(true);
                break;

            case "verifyApkSha256": {
                String filePath = call.argument("filePath");
                String expected = call.argument("expected");
                executor.execute(() -> {
                    boolean ok = verifyFileSha256(filePath, expected);
                    mainHandler.post(() -> result.success(ok));
                });
                break;
            }

            case "installApk": {
                String filePath = call.argument("filePath");
                boolean launched = launchApkInstaller(filePath);
                result.success(launched);
                break;
            }

            case "cleanupOldApks": {
                cleanupUpdateCache(call.argument("keepFileName"));
                result.success(true);
                break;
            }

            case "consumeUpdateTrigger": {
                boolean triggered = pendingUpdateTrigger;
                pendingUpdateTrigger = false;
                result.success(triggered);
                break;
            }

            case "isAddQuickTileSupported": {
                result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU);
                break;
            }

            case "promptAddQuickTile": {
                NotifyTileService.promptAddTile(activity, status ->
                        mainHandler.post(() -> result.success(status)));
                break;
            }

            case "requestPostNotificationsPermission":
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                        && !DeviceStateHelper.hasPostNotificationsPermission(context)) {
                    activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 1001);
                }
                result.success(true);
                break;

            case "requestCallPermissions": {
                List<String> perms = new ArrayList<>();
                if (!DeviceStateHelper.hasReadPhoneStatePermission(context)) {
                    perms.add(Manifest.permission.READ_PHONE_STATE);
                }
                if (!DeviceStateHelper.hasReadContactsPermission(context)) {
                    perms.add(Manifest.permission.READ_CONTACTS);
                }
                if (!perms.isEmpty()) {
                    activity.requestPermissions(perms.toArray(new String[0]), 1003);
                }
                RoleManager rm = (RoleManager) context.getSystemService(Context.ROLE_SERVICE);
                if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)
                        && !rm.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
                    activity.startActivityForResult(
                            rm.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING), 1002);
                }
                result.success(true);
                break;
            }

            default:
                result.notImplemented();
                break;
        }
    }

    private Map<String, Object> buildSystemStatus() {
        Map<String, Object> status = new HashMap<>();
        status.put("notificationListenerEnabled", DeviceStateHelper.isNotificationListenerEnabled(context));
        status.put("dndPolicyAccessGranted", DeviceStateHelper.hasNotificationPolicyAccess(context));
        status.put("ignoringBatteryOptimizations", DeviceStateHelper.isIgnoringBatteryOptimizations(context));
        status.put("postNotificationsGranted", DeviceStateHelper.hasPostNotificationsPermission(context));
        status.put("callScreeningRoleGranted", DeviceStateHelper.hasCallScreeningRole(context));
        status.put("readPhoneStateGranted", DeviceStateHelper.hasReadPhoneStatePermission(context));
        status.put("readContactsGranted", DeviceStateHelper.hasReadContactsPermission(context));
        status.put("ringerMode", DeviceStateHelper.getRingerMode(context));
        status.put("dndMode", DeviceStateHelper.getDndMode(context));
        status.put("audioRoute", DeviceStateHelper.getCurrentAudioRoute(context));
        status.put("mediaVolumePercent", DeviceStateHelper.getMediaVolumePercent(context));
        status.put("enabledAppCount", repository.getEnabledAppCount());
        status.put("isSpeaking", queueManager.isSpeaking());
        status.put("queueSize", queueManager.getQueueSize());
        status.put("ttsReady", queueManager.isTtsReady());
        status.put("diagnostics", DiagnosticsStore.snapshot(context));
        status.put("deviceInfo", Build.MANUFACTURER + " " + Build.MODEL + " (Android " + Build.VERSION.RELEASE + ")");
        status.put("appVersion", resolveAppVersion());
        return status;
    }

    private String resolveAppVersion() {
        try {
            PackageInfo info = context.getPackageManager().getPackageInfo(context.getPackageName(), 0);
            return info.versionName != null ? info.versionName : "1.0.0";
        } catch (Exception e) {
            return "1.0.0";
        }
    }

    private void openSettingsIntent(Intent intent) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            context.startActivity(intent);
        } catch (Exception ignored) {
            Intent fallback = new Intent(Settings.ACTION_SETTINGS);
            fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            context.startActivity(fallback);
        }
    }

    private List<Map<String, Object>> loadInstalledApplications() {
        PackageManager pm = context.getPackageManager();
        Intent launcherIntent = new Intent(Intent.ACTION_MAIN);
        launcherIntent.addCategory(Intent.CATEGORY_LAUNCHER);

        List<ResolveInfo> resolved = pm.queryIntentActivities(launcherIntent, 0);
        Map<String, AppRule> savedRules = repository.getAllAppRulesMap();
        Set<String> seenPackages = new HashSet<>();
        List<Map<String, Object>> apps = new ArrayList<>();
        String selfPkg = context.getPackageName();

        for (ResolveInfo info : resolved) {
            if (info.activityInfo == null) continue;
            String pkg = info.activityInfo.packageName;
            if (pkg == null || pkg.equals(selfPkg) || seenPackages.contains(pkg)) continue;
            seenPackages.add(pkg);

            CharSequence labelSeq = info.loadLabel(pm);
            String appName = labelSeq != null ? labelSeq.toString() : pkg;
            AppRule rule = savedRules.get(pkg);

            Map<String, Object> item = new HashMap<>();
            item.put("packageName", pkg);
            item.put("applicationName", appName);
            item.put("isEnabled", rule != null && rule.isEnabled);
            item.put("announcementMode", rule != null ? rule.announcementMode : "default");
            item.put("priority", rule != null && rule.priority);
            item.put("maxLength", rule != null ? rule.maxLength : 0);
            item.put("excludedCategories", rule != null ? rule.excludedCategories : "");
            item.put("speechRate", rule != null ? rule.speechRate : 0.0);
            item.put("speechPitch", rule != null ? rule.speechPitch : 0.0);
            item.put("triggerMode", rule != null ? rule.triggerMode : "inherit");
            item.put("appCategory", resolveAppCategory(info.activityInfo.applicationInfo, pkg));
            String encodedIcon = iconCache.get(pkg);
            if (encodedIcon == null) {
                encodedIcon = encodeIcon(info.loadIcon(pm));
                iconCache.put(pkg, encodedIcon);
            }
            item.put("iconBase64", encodedIcon);
            apps.add(item);
        }

        Collections.sort(apps, (a, b) -> {
            String nameA = String.valueOf(a.get("applicationName"));
            String nameB = String.valueOf(b.get("applicationName"));
            return nameA.compareToIgnoreCase(nameB);
        });
        return apps;
    }

    private static String encodeIcon(Drawable drawable) {
        if (drawable == null) return "";
        try {
            int size = 64;
            Bitmap bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(bitmap);
            drawable.setBounds(0, 0, size, size);
            drawable.draw(canvas);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            bitmap.compress(Bitmap.CompressFormat.PNG, 85, out);
            bitmap.recycle();
            return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP);
        } catch (Exception e) {
            return "";
        }
    }

    private static AppRule appRuleFromMap(Map<String, Object> args) {
        String pkg = (String) args.get("packageName");
        String name = (String) args.get("applicationName");
        boolean enabled = Boolean.TRUE.equals(args.get("isEnabled"));
        String mode = args.get("announcementMode") instanceof String
                ? (String) args.get("announcementMode")
                : "default";
        boolean priority = Boolean.TRUE.equals(args.get("priority"));
        int maxLength = args.get("maxLength") instanceof Number
                ? ((Number) args.get("maxLength")).intValue()
                : 0;
        String excluded = args.get("excludedCategories") instanceof String
                ? (String) args.get("excludedCategories")
                : "";
        double speechRate = args.get("speechRate") instanceof Number
                ? ((Number) args.get("speechRate")).doubleValue()
                : 0.0;
        double speechPitch = args.get("speechPitch") instanceof Number
                ? ((Number) args.get("speechPitch")).doubleValue()
                : 0.0;
        String triggerMode = args.get("triggerMode") instanceof String
                ? (String) args.get("triggerMode")
                : "inherit";
        return new AppRule(pkg, name == null ? pkg : name, enabled, mode, priority,
                maxLength, excluded, speechRate, speechPitch, triggerMode, System.currentTimeMillis());
    }

    private static final Set<String> SOCIAL_CHAT_PACKAGES = new HashSet<>(Arrays.asList(
            "com.whatsapp", "com.whatsapp.w4b", "org.telegram.messenger", "org.telegram.plus",
            "com.instagram.android", "com.facebook.orca", "com.facebook.katana", "com.facebook.lite",
            "org.thoughtcrime.securesms", "com.discord", "com.Slack", "com.microsoft.teams",
            "com.snapchat.android", "com.twitter.android", "com.reddit.frontpage",
            "com.linkedin.android", "com.instagram.barcelona", "com.viber.voip",
            "jp.naver.line.android", "com.tencent.mm", "com.google.android.apps.messaging",
            "com.samsung.android.messaging", "com.skype.raider", "us.zoom.videomeetings",
            "com.google.android.apps.tachyon", "com.google.android.apps.dynamite"
    ));

    private static final Set<String> EMAIL_PACKAGES = new HashSet<>(Arrays.asList(
            "com.google.android.gm", "com.microsoft.office.outlook", "com.yahoo.mobile.client.android.mail",
            "com.samsung.android.email.provider", "com.fsck.k9", "me.proton.android.mail",
            "net.thunderbird.android", "me.bluemail.mail"
    ));

    private static final Set<String> FINANCE_PACKAGES = new HashSet<>(Arrays.asList(
            "com.google.android.apps.nbu.paisa.user", "com.phonepe.app", "net.one97.paytm",
            "in.org.npci.upiapp", "in.amazon.mShop.android.shopping", "com.paypal.android.p2pmobile",
            "com.venmo", "com.squareup.cash", "com.revolut.revolut", "com.transferwise.android",
            "com.dreamplug.androidapp", "com.nextbillion.groww", "com.zerodha.kite3",
            "com.snapwork.hdfc", "com.sbi.lotusintouch", "com.csam.icici.bank.imobile",
            "com.axis.mobile", "com.msf.kbank.mobile"
    ));

    private static final Set<String> SHOPPING_PACKAGES = new HashSet<>(Arrays.asList(
            "com.amazon.mShop.android.shopping", "com.flipkart.android", "com.myntra.android",
            "in.swiggy.android", "com.application.zomato", "com.grofers.customerapp",
            "com.zeptoconsumerapp", "com.bigbasket.mobileapp", "com.ubercab",
            "com.olacabs.customer", "com.rapido.passenger", "com.ebay.mobile",
            "com.alibaba.aliexpresshd", "com.etsy.android", "com.shopify.arrive",
            "com.meesho.supply", "com.nykaa.app"
    ));

    private static final Set<String> MEDIA_PACKAGES = new HashSet<>(Arrays.asList(
            "com.google.android.youtube", "com.google.android.apps.youtube.music",
            "com.spotify.music", "com.netflix.mediaclient", "com.amazon.avod.thirdpartyclient",
            "in.startv.hotstar", "com.apple.android.music", "com.jio.media.jiobeats",
            "com.gaana", "tv.twitch.android.app", "com.soundcloud.android",
            "org.videolan.vlc", "com.mxtech.videoplayer.ad"
    ));

    private static String resolveAppCategory(ApplicationInfo appInfo, String pkg) {
        if (SOCIAL_CHAT_PACKAGES.contains(pkg)) return "social";
        if (EMAIL_PACKAGES.contains(pkg)) return "email";
        if (FINANCE_PACKAGES.contains(pkg)) return "finance";
        if (SHOPPING_PACKAGES.contains(pkg)) return "shopping";
        if (MEDIA_PACKAGES.contains(pkg)) return "media";

        if (appInfo != null) {
            switch (appInfo.category) {
                case ApplicationInfo.CATEGORY_SOCIAL:
                    return "social";
                case ApplicationInfo.CATEGORY_AUDIO:
                case ApplicationInfo.CATEGORY_VIDEO:
                case ApplicationInfo.CATEGORY_IMAGE:
                    return "media";
                case ApplicationInfo.CATEGORY_PRODUCTIVITY:
                case ApplicationInfo.CATEGORY_NEWS:
                case ApplicationInfo.CATEGORY_MAPS:
                    return "productivity";
                case ApplicationInfo.CATEGORY_GAME:
                    return "games";
                default:
                    break;
            }
        }
        return "other";
    }

    private boolean isInsideUpdatesCache(File file) {
        try {
            File updatesDir = new File(context.getCacheDir(), "updates").getCanonicalFile();
            String dirPath = updatesDir.getPath();
            String filePath = file.getCanonicalPath();
            return filePath.startsWith(dirPath + File.separator);
        } catch (Exception e) {
            return false;
        }
    }

    private boolean verifyFileSha256(String filePath, String expectedHex) {
        if (filePath == null || expectedHex == null || expectedHex.trim().isEmpty()) {
            return false;
        }
        File file = new File(filePath);
        if (!file.exists() || !isInsideUpdatesCache(file)) {
            return false;
        }
        try (FileInputStream fis = new FileInputStream(file)) {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            byte[] buf = new byte[8192];
            int read;
            while ((read = fis.read(buf)) != -1) {
                digest.update(buf, 0, read);
            }
            byte[] hash = digest.digest();
            StringBuilder sb = new StringBuilder(hash.length * 2);
            for (byte b : hash) {
                sb.append(String.format("%02x", b));
            }
            return sb.toString().equalsIgnoreCase(expectedHex.trim());
        } catch (Exception e) {
            return false;
        }
    }

    private boolean launchApkInstaller(String filePath) {
        if (filePath == null || filePath.trim().isEmpty()) return false;
        File file = new File(filePath);
        if (!file.exists() || file.length() <= 0 || !isInsideUpdatesCache(file)) {
            return false;
        }
        try {
            Uri uri = FileProvider.getUriForFile(context, context.getPackageName() + ".fileprovider", file);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, "application/vnd.android.package-archive");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            context.startActivity(intent);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    private void cleanupUpdateCache(String keepFileName) {
        File updatesDir = new File(context.getCacheDir(), "updates");
        if (!updatesDir.exists() || !updatesDir.isDirectory()) return;
        File[] files = updatesDir.listFiles();
        if (files == null) return;
        for (File f : files) {
            if (keepFileName != null && keepFileName.equals(f.getName())) {
                continue;
            }
            //noinspection ResultOfMethodCallIgnored
            f.delete();
        }
    }
}
