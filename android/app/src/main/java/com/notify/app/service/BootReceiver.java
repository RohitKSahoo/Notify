package com.notify.app.service;

import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.service.notification.NotificationListenerService;

/**
 * Restores listener binding and keep-alive service after device reboot or app update.
 */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        if (DeviceStateHelper.isNotificationListenerEnabled(context)) {
            NotificationListenerService.requestRebind(
                    new ComponentName(context, NotifyListenerService.class));
        }
        NotifyKeepAliveService.syncWithSettings(context);
        NotifyTileService.requestTileSync(context);
    }
}
