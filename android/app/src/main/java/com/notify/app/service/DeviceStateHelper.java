package com.notify.app.service;

import android.Manifest;
import android.app.KeyguardManager;
import android.app.NotificationManager;
import android.app.role.RoleManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.media.AudioDeviceInfo;
import android.media.AudioManager;
import android.net.Uri;
import android.os.Build;
import android.os.PowerManager;
import android.provider.Settings;

import java.util.ArrayList;
import java.util.List;

/**
 * Queries Android system state: permissions, ringer mode, DND filter, audio route, and volume.
 */
public final class DeviceStateHelper {
    private DeviceStateHelper() {}

    public static boolean isNotificationListenerEnabled(Context context) {
        String flat = Settings.Secure.getString(
                context.getContentResolver(),
                "enabled_notification_listeners");
        if (flat == null || flat.isEmpty()) {
            return false;
        }
        ComponentName target = new ComponentName(context, NotifyListenerService.class);
        String targetFlat = target.flattenToString();
        String targetShort = target.flattenToShortString();
        for (String entry : flat.split(":")) {
            if (entry.equals(targetFlat) || entry.equals(targetShort)) {
                return true;
            }
        }
        return false;
    }

    public static boolean hasNotificationPolicyAccess(Context context) {
        NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        return nm != null && nm.isNotificationPolicyAccessGranted();
    }

    public static boolean isIgnoringBatteryOptimizations(Context context) {
        PowerManager pm = (PowerManager) context.getSystemService(Context.POWER_SERVICE);
        return pm != null && pm.isIgnoringBatteryOptimizations(context.getPackageName());
    }

    public static boolean hasPostNotificationsPermission(Context context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return true;
        }
        return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                == PackageManager.PERMISSION_GRANTED;
    }

    public static boolean hasCallScreeningRole(Context context) {
        RoleManager rm = (RoleManager) context.getSystemService(Context.ROLE_SERVICE);
        return rm != null
                && rm.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)
                && rm.isRoleHeld(RoleManager.ROLE_CALL_SCREENING);
    }

    public static boolean hasReadPhoneStatePermission(Context context) {
        return context.checkSelfPermission(Manifest.permission.READ_PHONE_STATE)
                == PackageManager.PERMISSION_GRANTED;
    }

    public static boolean hasReadContactsPermission(Context context) {
        return context.checkSelfPermission(Manifest.permission.READ_CONTACTS)
                == PackageManager.PERMISSION_GRANTED;
    }

    public static boolean isInActiveCall(Context context) {
        AudioManager am = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return false;
        int mode = am.getMode();
        return mode == AudioManager.MODE_IN_CALL || mode == AudioManager.MODE_IN_COMMUNICATION;
    }

    public static boolean isDeviceLocked(Context context) {
        KeyguardManager km = (KeyguardManager) context.getSystemService(Context.KEYGUARD_SERVICE);
        PowerManager pm = (PowerManager) context.getSystemService(Context.POWER_SERVICE);
        boolean keyguardLocked = km != null && km.isKeyguardLocked();
        boolean screenOff = pm != null && !pm.isInteractive();
        return keyguardLocked || screenOff;
    }

    public static List<Intent> getOemAutostartIntents(Context context) {
        List<Intent> intents = new ArrayList<>();
        String[][] targets = new String[][]{
                // Xiaomi / Redmi / POCO (HyperOS / MIUI)
                {"com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"},
                // OnePlus / Oppo / Realme (OxygenOS / ColorOS)
                {"com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"},
                {"com.oplus.battery", "com.oplus.powermanager.fuelgaue.PowerUsageModelActivity"},
                {"com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"},
                // Vivo / iQOO
                {"com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"},
                {"com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"},
                // Samsung (Device Care / Battery)
                {"com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"},
        };
        for (String[] t : targets) {
            Intent i = new Intent();
            i.setComponent(new ComponentName(t[0], t[1]));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            intents.add(i);
        }
        Intent appDetails = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS);
        appDetails.setData(Uri.parse("package:" + context.getPackageName()));
        appDetails.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        intents.add(appDetails);
        return intents;
    }

    public static String getRingerMode(Context context) {
        AudioManager am = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return "normal";
        switch (am.getRingerMode()) {
            case AudioManager.RINGER_MODE_SILENT:
                return "silent";
            case AudioManager.RINGER_MODE_VIBRATE:
                return "vibrate";
            default:
                return "normal";
        }
    }

    public static String getDndMode(Context context) {
        NotificationManager nm = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm == null) return "unknown";
        int filter = nm.getCurrentInterruptionFilter();
        switch (filter) {
            case NotificationManager.INTERRUPTION_FILTER_ALL:
                return "off";
            case NotificationManager.INTERRUPTION_FILTER_PRIORITY:
                return "priority";
            case NotificationManager.INTERRUPTION_FILTER_NONE:
                return "none";
            case NotificationManager.INTERRUPTION_FILTER_ALARMS:
                return "alarms";
            default:
                return "unknown";
        }
    }

    public static String getCurrentAudioRoute(Context context) {
        AudioManager am = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return "speaker";
        AudioDeviceInfo[] devices = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS);
        boolean hasWired = false;
        for (AudioDeviceInfo device : devices) {
            int type = device.getType();
            if (type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP
                    || type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
                    || type == AudioDeviceInfo.TYPE_BLE_HEADSET
                    || type == AudioDeviceInfo.TYPE_BLE_SPEAKER) {
                return "bluetooth";
            }
            if (type == AudioDeviceInfo.TYPE_WIRED_HEADSET
                    || type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES
                    || type == AudioDeviceInfo.TYPE_USB_HEADSET
                    || type == AudioDeviceInfo.TYPE_USB_DEVICE
                    || type == AudioDeviceInfo.TYPE_HEARING_AID
                    || type == AudioDeviceInfo.TYPE_LINE_ANALOG
                    || type == AudioDeviceInfo.TYPE_AUX_LINE) {
                hasWired = true;
            }
        }
        return hasWired ? "wired" : "speaker";
    }

    public static int getMediaVolumePercent(Context context) {
        AudioManager am = (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (am == null) return 0;
        int current = am.getStreamVolume(AudioManager.STREAM_MUSIC);
        int max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
        if (max <= 0) return 0;
        return Math.round((current * 100f) / max);
    }
}
