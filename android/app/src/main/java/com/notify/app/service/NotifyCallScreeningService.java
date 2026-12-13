package com.notify.app.service;

import android.database.Cursor;
import android.net.Uri;
import android.provider.ContactsContract;
import android.telecom.Call;
import android.telecom.CallScreeningService;

import androidx.annotation.NonNull;

import com.notify.app.data.DiagnosticsStore;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;

import java.util.Calendar;

/**
 * Announces incoming cellular calls via CallScreeningService (API 29+) without READ_CALL_LOG.
 */
public class NotifyCallScreeningService extends CallScreeningService {
    public static final String CELLULAR_CALL_KEY = "cellular_call";

    @Override
    public void onScreenCall(@NonNull Call.Details callDetails) {
        // Never block or delay the incoming call.
        respondToCall(callDetails, new CallResponse.Builder().build());

        if (callDetails.getCallDirection() != Call.Details.DIRECTION_INCOMING) {
            return;
        }

        DiagnosticsStore.increment(this, "detected");
        NotifyRepository repo = NotifyRepository.getInstance(this);
        GlobalSettings settings = repo.getGlobalSettings();

        if (!settings.masterEnabled || settings.isPaused || !settings.announceCalls) {
            DiagnosticsStore.increment(this, "filtered");
            return;
        }

        String ringerMode = DeviceStateHelper.getRingerMode(this);
        String dndMode = DeviceStateHelper.getDndMode(this);
        String audioRoute = DeviceStateHelper.getCurrentAudioRoute(this);
        boolean isLocked = DeviceStateHelper.isDeviceLocked(this);

        if (settings.onlyWhenLocked) {
            if (!isLocked) {
                DiagnosticsStore.increment(this, "filtered");
                return;
            }
        } else {
            if (!"off".equals(dndMode) && !"unknown".equals(dndMode) && !settings.announceInDnd) {
                DiagnosticsStore.increment(this, "filtered");
                return;
            }
            if ("off".equals(dndMode) && !"normal".equals(ringerMode) && !settings.announceInSilent) {
                DiagnosticsStore.increment(this, "filtered");
                return;
            }
        }
        if ("private_only".equals(settings.bluetoothPreference) && "speaker".equals(audioRoute)) {
            DiagnosticsStore.increment(this, "filtered");
            return;
        }
        if (!NotificationFilter.isWithinActiveSchedule(repo.getSchedules(), "", Calendar.getInstance())) {
            DiagnosticsStore.increment(this, "filtered");
            return;
        }

        String spokenText = formatCallAnnouncement(settings.announceCallerName, resolveCallerName(callDetails));
        AnnouncementQueueManager.getInstance(this).enqueue(
                new AnnouncementQueueManager.QueueItem(
                        CELLULAR_CALL_KEY,
                        getPackageName(),
                        "Phone Call",
                        "call",
                        spokenText,
                        true,
                        true,
                        0.0,
                        0.0));
    }

    public static String formatCallAnnouncement(boolean includeCallerName, String callerName) {
        String safeCaller = callerName == null ? "" : callerName.trim();
        if (!includeCallerName || safeCaller.isEmpty()) {
            return "Incoming call.";
        }
        return "Incoming call from " + safeCaller + ".";
    }

    private String resolveCallerName(Call.Details details) {
        CharSequence display = details.getCallerDisplayName();
        if (display != null && display.length() > 0) {
            return display.toString().trim();
        }
        Uri handle = details.getHandle();
        if (handle != null && DeviceStateHelper.hasReadContactsPermission(this)) {
            String number = handle.getSchemeSpecificPart();
            if (number != null && !number.isEmpty()) {
                String contactName = lookupContactName(number);
                if (!contactName.isEmpty()) {
                    return contactName;
                }
            }
        }
        return "Unknown caller";
    }

    private String lookupContactName(String phoneNumber) {
        Uri uri = Uri.withAppendedPath(
                ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                Uri.encode(phoneNumber));
        try (Cursor c = getContentResolver().query(
                uri,
                new String[]{ContactsContract.PhoneLookup.DISPLAY_NAME},
                null,
                null,
                null)) {
            if (c != null && c.moveToFirst()) {
                String name = c.getString(0);
                if (name != null && !name.trim().isEmpty()) {
                    return name.trim();
                }
            }
        } catch (Exception ignored) {
        }
        return "";
    }
}
