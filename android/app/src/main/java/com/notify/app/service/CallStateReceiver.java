package com.notify.app.service;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.telephony.TelephonyManager;

/**
 * Stops cellular call announcements immediately when the call is answered (OFFHOOK) or ended (IDLE).
 */
public class CallStateReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null || !TelephonyManager.ACTION_PHONE_STATE_CHANGED.equals(intent.getAction())) {
            return;
        }
        String state = intent.getStringExtra(TelephonyManager.EXTRA_STATE);
        if (TelephonyManager.EXTRA_STATE_OFFHOOK.equals(state)
                || TelephonyManager.EXTRA_STATE_IDLE.equals(state)) {
            AnnouncementQueueManager.getInstance(context)
                    .stopByNotificationKey(NotifyCallScreeningService.CELLULAR_CALL_KEY);
        }
    }
}
