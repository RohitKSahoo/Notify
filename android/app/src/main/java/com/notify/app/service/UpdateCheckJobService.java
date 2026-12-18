package com.notify.app.service;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.os.Build;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;

import com.notify.app.MainActivity;
import com.notify.app.R;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Daily background JobService that checks GitHub Releases with ETag caching
 * and posts a one-time notification per newer release.
 */
public class UpdateCheckJobService extends JobService {
    public static final int JOB_ID = 4102;
    public static final String EXTRA_TRIGGER_UPDATE_CHECK = "trigger_update_check";
    private static final int NOTIFICATION_ID = 4103;
    private static final String CHANNEL_ID = "notify_updates";
    private static final String PREFS_NAME = "notify_updater_prefs";
    private static final String LATEST_RELEASE_URL =
            "https://api.github.com/repos/RohitKSahoo/Notify/releases/latest";

    private final ExecutorService executor = Executors.newSingleThreadExecutor();

    public static void schedule(Context context) {
        JobScheduler scheduler = (JobScheduler) context.getSystemService(Context.JOB_SCHEDULER_SERVICE);
        if (scheduler == null || scheduler.getPendingJob(JOB_ID) != null) {
            return;
        }
        JobInfo job = new JobInfo.Builder(
                JOB_ID,
                new ComponentName(context, UpdateCheckJobService.class))
                .setPeriodic(24L * 60L * 60L * 1000L)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setRequiresBatteryNotLow(true)
                .setPersisted(true)
                .build();
        try {
            scheduler.schedule(job);
        } catch (Exception ignored) {
        }
    }

    @Override
    public boolean onStartJob(JobParameters params) {
        executor.execute(() -> {
            try {
                checkAndNotify(getApplicationContext());
            } finally {
                jobFinished(params, false);
            }
        });
        return true;
    }

    @Override
    public boolean onStopJob(JobParameters params) {
        return true;
    }

    private void checkAndNotify(Context context) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        String currentVersion = resolveVersionName(context);
        String savedEtag = prefs.getString("etag", "");
        String cachedJson = prefs.getString("cachedJson", "");
        String skippedVersion = prefs.getString("skippedVersion", "");
        String notifiedVersion = prefs.getString("notifiedVersion", "");

        HttpURLConnection conn = null;
        try {
            URL url = new URL(LATEST_RELEASE_URL);
            conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("GET");
            conn.setConnectTimeout(12_000);
            conn.setReadTimeout(12_000);
            conn.setRequestProperty("Accept", "application/vnd.github+json");
            conn.setRequestProperty("User-Agent", "Notify/" + currentVersion);
            if (!savedEtag.isEmpty() && !cachedJson.isEmpty()) {
                conn.setRequestProperty("If-None-Match", savedEtag);
            }

            int code = conn.getResponseCode();
            long nowMs = System.currentTimeMillis();
            String jsonBody = cachedJson;

            if (code == HttpURLConnection.HTTP_NOT_MODIFIED) {
                prefs.edit().putLong("lastCheckedAt", nowMs).apply();
            } else if (code == HttpURLConnection.HTTP_OK) {
                StringBuilder sb = new StringBuilder();
                try (BufferedReader reader = new BufferedReader(new InputStreamReader(conn.getInputStream()))) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        sb.append(line);
                    }
                }
                jsonBody = sb.toString();
                String newEtag = conn.getHeaderField("ETag");
                prefs.edit()
                        .putString("etag", newEtag == null ? "" : newEtag)
                        .putLong("lastCheckedAt", nowMs)
                        .putString("cachedJson", jsonBody)
                        .apply();
            } else {
                return;
            }

            if (jsonBody == null || jsonBody.isEmpty()) return;
            JSONObject json = new JSONObject(jsonBody);
            if (json.optBoolean("draft", false) || json.optBoolean("prerelease", false)) {
                return;
            }

            String latest = stripVersionPrefix(json.optString("tag_name", ""));
            if (shouldNotify(currentVersion, latest, skippedVersion, notifiedVersion)) {
                if (postUpdateNotification(context, latest)) {
                    prefs.edit().putString("notifiedVersion", latest).apply();
                }
            }
        } catch (Exception ignored) {
        } finally {
            if (conn != null) {
                conn.disconnect();
            }
        }
    }

    static boolean shouldNotify(
            String currentVersion,
            String latestVersion,
            String skippedVersion,
            String notifiedVersion) {
        if (latestVersion == null || latestVersion.isEmpty()) return false;
        if (latestVersion.equals(skippedVersion) || latestVersion.equals(notifiedVersion)) {
            return false;
        }
        return isNewerSemVer(currentVersion, latestVersion);
    }

    static boolean isNewerSemVer(String currentRaw, String latestRaw) {
        int[] cur = parseCore(currentRaw);
        int[] lat = parseCore(latestRaw);
        if (cur == null || lat == null) return false;
        for (int i = 0; i < 3; i++) {
            if (lat[i] > cur[i]) return true;
            if (lat[i] < cur[i]) return false;
        }
        return false;
    }

    private static int[] parseCore(String raw) {
        if (raw == null) return null;
        String cleaned = stripVersionPrefix(raw.trim());
        if (cleaned.isEmpty()) return null;
        int plus = cleaned.indexOf('+');
        if (plus != -1) cleaned = cleaned.substring(0, plus);
        int dash = cleaned.indexOf('-');
        if (dash != -1) cleaned = cleaned.substring(0, dash);
        String[] parts = cleaned.split("\\.");
        if (parts.length == 0 || parts.length > 3) return null;
        int[] nums = new int[]{0, 0, 0};
        try {
            for (int i = 0; i < parts.length; i++) {
                int v = Integer.parseInt(parts[i].trim());
                if (v < 0) return null;
                nums[i] = v;
            }
            return nums;
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static String stripVersionPrefix(String raw) {
        if (raw == null) return "";
        String s = raw.trim();
        if (s.startsWith("v") || s.startsWith("V")) {
            return s.substring(1);
        }
        return s;
    }

    private static String resolveVersionName(Context context) {
        try {
            PackageInfo info = context.getPackageManager().getPackageInfo(context.getPackageName(), 0);
            return info.versionName != null ? info.versionName : "1.0.0";
        } catch (Exception e) {
            return "1.0.0";
        }
    }

    private static boolean postUpdateNotification(Context context, String version) {
        if (!DeviceStateHelper.hasPostNotificationsPermission(context)) {
            return false;
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) {
                NotificationChannel channel = new NotificationChannel(
                        CHANNEL_ID,
                        "App Updates",
                        NotificationManager.IMPORTANCE_DEFAULT);
                channel.setDescription("Notifies once when a new Notify release is available");
                nm.createNotificationChannel(channel);
            }
        }

        Intent intent = new Intent(context, MainActivity.class);
        intent.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        intent.putExtra(EXTRA_TRIGGER_UPDATE_CHECK, true);

        PendingIntent pendingIntent = PendingIntent.getActivity(
                context,
                NOTIFICATION_ID,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_notify)
                .setColor(0xFFD97757)
                .setContentTitle("Notify Update Available")
                .setContentText("Version v" + version + " is ready to install.")
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setContentIntent(pendingIntent)
                .setAutoCancel(true);

        try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, builder.build());
            return true;
        } catch (SecurityException e) {
            return false;
        }
    }
}
