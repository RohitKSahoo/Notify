package com.notify.app;

import android.content.Intent;

import androidx.annotation.NonNull;

import com.notify.app.service.UpdateCheckJobService;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;

public class MainActivity extends FlutterActivity {
    private NotifyChannelHandler channelHandler;

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        channelHandler = new NotifyChannelHandler(this, flutterEngine.getDartExecutor().getBinaryMessenger());
        handleUpdateIntent(getIntent(), false);
    }

    @Override
    protected void onNewIntent(@NonNull Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        handleUpdateIntent(intent, true);
    }

    private void handleUpdateIntent(Intent intent, boolean isWarmLaunch) {
        if (channelHandler == null || intent == null) return;
        if (intent.getBooleanExtra(UpdateCheckJobService.EXTRA_TRIGGER_UPDATE_CHECK, false)) {
            intent.removeExtra(UpdateCheckJobService.EXTRA_TRIGGER_UPDATE_CHECK);
            if (isWarmLaunch) {
                channelHandler.emitUpdateTrigger();
            } else {
                channelHandler.setPendingUpdateTrigger(true);
            }
        }
    }
}
