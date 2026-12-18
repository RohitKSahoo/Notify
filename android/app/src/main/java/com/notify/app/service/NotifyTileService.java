package com.notify.app.service;

import android.app.Activity;
import android.app.PendingIntent;
import android.app.StatusBarManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.drawable.Icon;
import android.os.Build;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

import androidx.core.content.ContextCompat;

import com.notify.app.MainActivity;
import com.notify.app.R;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;

import java.util.function.Consumer;

/**
 * Quick Settings Tile that toggles Notify's master announcement state directly
 * from the Android notification shade without booting the Flutter engine.
 */
public class NotifyTileService extends TileService {

    @Override
    public void onStartListening() {
        super.onStartListening();
        syncTile();
    }

    @Override
    public void onClick() {
        super.onClick();
        if (!DeviceStateHelper.isNotificationListenerEnabled(this)) {
            openAppAndCollapse();
            return;
        }

        NotifyRepository repo = NotifyRepository.getInstance(this);
        GlobalSettings settings = repo.getGlobalSettings();
        settings.masterEnabled = !settings.masterEnabled;
        repo.updateGlobalSettings(settings);
        NotifyKeepAliveService.syncWithSettings(this);
        syncTile();
    }

    private void syncTile() {
        Tile tile = getQsTile();
        if (tile == null) return;

        boolean listenerReady = DeviceStateHelper.isNotificationListenerEnabled(this);
        GlobalSettings settings = NotifyRepository.getInstance(this).getGlobalSettings();

        String subtitle;
        if (!listenerReady) {
            tile.setState(Tile.STATE_UNAVAILABLE);
            subtitle = "Setup needed";
        } else if (settings.masterEnabled) {
            tile.setState(Tile.STATE_ACTIVE);
            subtitle = "Active";
        } else {
            tile.setState(Tile.STATE_INACTIVE);
            subtitle = "Paused";
        }

        tile.setLabel("Notify");
        tile.setIcon(Icon.createWithResource(this, R.drawable.ic_stat_notify));
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.setSubtitle(subtitle);
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            tile.setStateDescription(subtitle);
        }
        tile.updateTile();
    }

    private void openAppAndCollapse() {
        Intent intent = new Intent(this, MainActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            PendingIntent pi = PendingIntent.getActivity(
                    this,
                    0,
                    intent,
                    PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            startActivityAndCollapse(pi);
        } else {
            @SuppressWarnings("deprecation")
            Runnable legacyStart = () -> startActivityAndCollapse(intent);
            legacyStart.run();
        }
    }

    /**
     * Requests SystemUI to refresh the tile state when settings change inside the app or on boot.
     */
    public static void requestTileSync(Context context) {
        if (context == null) return;
        Context appCtx = context.getApplicationContext();
        try {
            requestListeningState(appCtx, new ComponentName(appCtx, NotifyTileService.class));
        } catch (Exception ignored) {
            // SystemUI may reject before user unlocks or if tile service is not yet resolved.
        }
    }

    /**
     * Prompts the user to add the Notify Quick Settings Tile on Android 13+ (API 33+).
     */
    public static void promptAddTile(Activity activity, Consumer<String> callback) {
        if (activity == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            callback.accept("unsupported");
            return;
        }
        StatusBarManager sbm = activity.getSystemService(StatusBarManager.class);
        if (sbm == null) {
            callback.accept("unsupported");
            return;
        }
        sbm.requestAddTileService(
                new ComponentName(activity, NotifyTileService.class),
                "Notify",
                Icon.createWithResource(activity, R.drawable.ic_stat_notify),
                ContextCompat.getMainExecutor(activity),
                resultCode -> {
                    if (resultCode == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED) {
                        callback.accept("added");
                    } else if (resultCode == StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED) {
                        callback.accept("already_added");
                    } else {
                        callback.accept("not_added");
                    }
                });
    }
}
