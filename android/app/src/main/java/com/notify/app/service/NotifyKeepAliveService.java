package com.notify.app.service;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.IBinder;
import android.service.notification.NotificationListenerService;

import com.notify.app.MainActivity;
import com.notify.app.R;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;

/**
 * Lightweight sticky foreground service that prevents aggressive OEMs from killing
 * Notify when swiped from Recents, and rebinds NotificationListenerService if needed.
 */
public class NotifyKeepAliveService extends Service {
    private static final String CHANNEL_ID = "notify_keep_alive";
    private static final int NOTIFICATION_ID = 1042;

    public static void syncWithSettings(Context context) {
        GlobalSettings settings = NotifyRepository.getInstance(context).getGlobalSettings();
        Intent intent = new Intent(context, NotifyKeepAliveService.class);
        if (settings.masterEnabled && settings.keepAliveEnabled) {
            try {
                context.startForegroundService(intent);
            } catch (Exception ignored) {
                // Background FGS start may be restricted on Android 12+ until app opens.
            }
        } else {
            context.stopService(intent);
        }
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        GlobalSettings settings = NotifyRepository.getInstance(this).getGlobalSettings();
        if (!settings.masterEnabled || !settings.keepAliveEnabled) {
            stopSelf();
            return START_NOT_STICKY;
        }
        ensureChannel();
        Notification notification = buildNotification();
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK);
            } else {
                startForeground(NOTIFICATION_ID, notification);
            }
        } catch (Exception ignored) {
        }
        return START_STICKY;
    }

    @Override
    public void onTaskRemoved(Intent rootIntent) {
        super.onTaskRemoved(rootIntent);
        // On aggressive OEMs, re-request NotificationListenerService bind when task is swiped away.
        if (DeviceStateHelper.isNotificationListenerEnabled(this)) {
            NotificationListenerService.requestRebind(
                    new ComponentName(this, NotifyListenerService.class));
        }
        syncWithSettings(this);
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    private void ensureChannel() {
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null || nm.getNotificationChannel(CHANNEL_ID) != null) return;
        NotificationChannel channel = new NotificationChannel(
                CHANNEL_ID,
                "Background Listener",
                NotificationManager.IMPORTANCE_MIN);
        channel.setDescription("Keeps Notify active to announce incoming notifications.");
        channel.setShowBadge(false);
        channel.setSound(null, null);
        nm.createNotificationChannel(channel);
    }

    private Notification buildNotification() {
        Intent launch = new Intent(this, MainActivity.class);
        launch.setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent pi = PendingIntent.getActivity(
                this,
                0,
                launch,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

        return new Notification.Builder(this, CHANNEL_ID)
                .setContentTitle("Notify is active")
                .setContentText("Listening for selected notifications in background")
                .setSmallIcon(R.drawable.ic_stat_notify)
                .setColor(0xFFD97757)
                .setContentIntent(pi)
                .setOngoing(true)
                .build();
    }
}
