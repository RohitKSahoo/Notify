package com.notify.app.service;

import android.bluetooth.BluetoothDevice;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.media.AudioAttributes;
import android.media.AudioFocusRequest;
import android.media.AudioManager;
import android.media.Ringtone;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;
import android.speech.tts.Voice;

import com.notify.app.data.DiagnosticsStore;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.NotifyRepository;

import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Manages TextToSpeech lifecycle, AudioFocus, and sequential announcement queue.
 */
public class AnnouncementQueueManager {
    public interface EventListener {
        void onEvent(Map<String, Object> event);
    }

    public static class QueueItem {
        public final String utteranceId;
        public final String notificationKey;
        public final String packageName;
        public final String appName;
        public final String mode;
        public final String spokenText;
        public final boolean priority;
        public final boolean recordHistory;
        public final double speechRateOverride;
        public final double speechPitchOverride;
        public final boolean repeatUntilStopped;
        public final int repeatCount;

        public QueueItem(
                String packageName,
                String appName,
                String mode,
                String spokenText,
                boolean priority,
                boolean recordHistory) {
            this(null, packageName, appName, mode, spokenText, priority, recordHistory, 0.0, 0.0);
        }

        public QueueItem(
                String notificationKey,
                String packageName,
                String appName,
                String mode,
                String spokenText,
                boolean priority,
                boolean recordHistory) {
            this(notificationKey, packageName, appName, mode, spokenText, priority, recordHistory, 0.0, 0.0);
        }

        public QueueItem(
                String notificationKey,
                String packageName,
                String appName,
                String mode,
                String spokenText,
                boolean priority,
                boolean recordHistory,
                double speechRateOverride,
                double speechPitchOverride) {
            this(notificationKey, packageName, appName, mode, spokenText, priority,
                    recordHistory, speechRateOverride, speechPitchOverride, false, 0);
        }

        public QueueItem(
                String notificationKey,
                String packageName,
                String appName,
                String mode,
                String spokenText,
                boolean priority,
                boolean recordHistory,
                double speechRateOverride,
                double speechPitchOverride,
                boolean repeatUntilStopped) {
            this(notificationKey, packageName, appName, mode, spokenText, priority,
                    recordHistory, speechRateOverride, speechPitchOverride, repeatUntilStopped, 0);
        }

        public QueueItem(
                String notificationKey,
                String packageName,
                String appName,
                String mode,
                String spokenText,
                boolean priority,
                boolean recordHistory,
                double speechRateOverride,
                double speechPitchOverride,
                boolean repeatUntilStopped,
                int repeatCount) {
            this.utteranceId = UUID.randomUUID().toString();
            this.notificationKey = notificationKey;
            this.packageName = packageName;
            this.appName = appName;
            this.mode = mode;
            this.spokenText = spokenText;
            this.priority = priority;
            this.recordHistory = recordHistory;
            this.speechRateOverride = speechRateOverride;
            this.speechPitchOverride = speechPitchOverride;
            this.repeatUntilStopped = repeatUntilStopped;
            this.repeatCount = repeatCount;
        }
    }

    private static final int MAX_QUEUE_SIZE = 20;
    private static final int MAX_CALL_REPEATS = 8;
    private static final long CALL_REPEAT_DELAY_MS = 3000L;
    private static volatile AnnouncementQueueManager instance;

    private final Context appContext;
    private final NotifyRepository repository;
    private final AudioManager audioManager;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final LinkedList<QueueItem> queue = new LinkedList<>();
    private final Map<String, QueueItem> activeUtterances = new HashMap<>();

    private TextToSpeech tts;
    private boolean ttsReady = false;
    private boolean ttsInitializing = false;
    private int ttsInitRetryCount = 0;
    private boolean isSpeaking = false;
    private Integer savedVolumeToRestore = null;
    private Integer savedRingVolumeToRestore = null;
    private String pendingRepeatKey = null;
    private Runnable pendingRepeatRunnable = null;
    private PowerManager.WakeLock wakeLock;
    private AudioFocusRequest focusRequest;
    private Ringtone activeCallRingtone;
    private final Runnable stopRingRunnable = this::stopCallRing;
    private volatile EventListener eventListener;

    private AnnouncementQueueManager(Context context) {
        this.appContext = context.getApplicationContext();
        this.repository = NotifyRepository.getInstance(appContext);
        this.audioManager = (AudioManager) appContext.getSystemService(Context.AUDIO_SERVICE);
        registerAudioRouteReceiver();
        initTts();
    }

    private void registerAudioRouteReceiver() {
        IntentFilter filter = new IntentFilter();
        filter.addAction(AudioManager.ACTION_AUDIO_BECOMING_NOISY);
        filter.addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED);
        appContext.registerReceiver(new BroadcastReceiver() {
            @Override
            public void onReceive(Context context, Intent intent) {
                if ("private_only".equals(repository.getGlobalSettings().bluetoothPreference)
                        && "speaker".equals(DeviceStateHelper.getCurrentAudioRoute(appContext))) {
                    drainWithStatus("skipped", "private_audio_disconnected");
                }
            }
        }, filter);
    }

    public static AnnouncementQueueManager getInstance(Context context) {
        if (instance == null) {
            synchronized (AnnouncementQueueManager.class) {
                if (instance == null) {
                    instance = new AnnouncementQueueManager(context);
                }
            }
        }
        return instance;
    }

    public void setEventListener(EventListener listener) {
        this.eventListener = listener;
    }

    public synchronized boolean isSpeaking() {
        return isSpeaking;
    }

    public synchronized int getQueueSize() {
        return queue.size();
    }

    public synchronized boolean isTtsReady() {
        return ttsReady;
    }

    private synchronized void initTts() {
        if (ttsInitializing || ttsReady) return;
        ttsInitializing = true;
        tts = new TextToSpeech(appContext, status -> {
            synchronized (AnnouncementQueueManager.this) {
                ttsInitializing = false;
                if (status == TextToSpeech.SUCCESS) {
                    ttsReady = true;
                    ttsInitRetryCount = 0;
                    AudioAttributes attrs = new AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build();
                    tts.setAudioAttributes(attrs);
                    tts.setOnUtteranceProgressListener(new UtteranceProgressListener() {
                        @Override
                        public void onStart(String utteranceId) {
                            synchronized (AnnouncementQueueManager.this) {
                                isSpeaking = true;
                            }
                            emitStateChanged();
                        }

                        @Override
                        public void onDone(String utteranceId) {
                            handleUtteranceFinished(utteranceId, true, "");
                        }

                        @Override
                        public void onError(String utteranceId) {
                            handleUtteranceFinished(utteranceId, false, "tts_error");
                        }
                    });
                    processNext();
                } else {
                    ttsReady = false;
                    DiagnosticsStore.increment(appContext, "ttsErrors");
                    if (ttsInitRetryCount < 2) {
                        ttsInitRetryCount++;
                        mainHandler.postDelayed(this::initTts, 2000L);
                    } else {
                        drainWithStatus("failed", "tts_init_failed");
                    }
                }
            }
        });
    }

    public synchronized void enqueue(QueueItem item) {
        if (queue.size() >= MAX_QUEUE_SIZE) {
            queue.removeLast();
        }
        if (item.priority) {
            int insertIdx = 0;
            while (insertIdx < queue.size() && queue.get(insertIdx).priority) {
                insertIdx++;
            }
            queue.add(insertIdx, item);
        } else {
            queue.addLast(item);
        }

        if (!ttsReady && !ttsInitializing) {
            initTts();
        } else if (ttsReady && !isSpeaking) {
            processNext();
        }
        emitStateChanged();
    }

    public synchronized void speakTest(String text) {
        QueueItem item = new QueueItem(
                appContext.getPackageName(),
                "Notify",
                "test",
                text == null || text.trim().isEmpty()
                        ? "Notify announcement engine is working."
                        : text.trim(),
                true,
                true);
        enqueue(item);
    }

    public synchronized void stopCurrent() {
        cancelPendingCallRepeat();
        stopCallRing();
        if (tts != null && ttsReady) {
            tts.stop();
        }
        activeUtterances.clear();
        isSpeaking = false;
        abandonAudioFocus();
        restoreRingVolumeIfNeeded();
        if (queue.isEmpty()) {
            restoreVolumeIfNeeded();
            releaseWakeLock();
        }
        emitStateChanged();
        processNext();
    }

    public synchronized void cancelByNotificationKey(String notificationKey) {
        if (notificationKey == null || notificationKey.isEmpty()) return;
        boolean removed = queue.removeIf(item -> notificationKey.equals(item.notificationKey));
        if (removed) {
            emitStateChanged();
        }
    }

    public synchronized void stopByNotificationKey(String notificationKey) {
        if (notificationKey == null || notificationKey.isEmpty()) return;
        if (notificationKey.equals(pendingRepeatKey)) {
            cancelPendingCallRepeat();
        }
        boolean removed = queue.removeIf(item -> notificationKey.equals(item.notificationKey));
        boolean isActive = false;
        for (QueueItem item : activeUtterances.values()) {
            if (notificationKey.equals(item.notificationKey)) {
                isActive = true;
                break;
            }
        }
        if (isActive) {
            stopCurrent();
        } else {
            restoreRingVolumeIfNeeded();
            if (removed) {
                emitStateChanged();
            }
        }
    }

    public synchronized void clearQueue() {
        cancelPendingCallRepeat();
        stopCallRing();
        queue.clear();
        if (tts != null && ttsReady) {
            tts.stop();
        }
        activeUtterances.clear();
        isSpeaking = false;
        abandonAudioFocus();
        restoreRingVolumeIfNeeded();
        restoreVolumeIfNeeded();
        releaseWakeLock();
        emitStateChanged();
    }

    public synchronized List<String> getAvailableLanguages() {
        List<String> result = new ArrayList<>();
        if (tts != null && ttsReady) {
            Set<Locale> locales = tts.getAvailableLanguages();
            if (locales != null) {
                for (Locale locale : locales) {
                    result.add(locale.toLanguageTag());
                }
            }
        }
        if (result.isEmpty()) {
            result.add("en-US");
        }
        Collections.sort(result);
        return result;
    }

    public synchronized List<Map<String, Object>> getAvailableVoices(String languageTag) {
        List<Map<String, Object>> result = new ArrayList<>();
        if (tts == null || !ttsReady) {
            return result;
        }
        Set<Voice> voices = tts.getVoices();
        if (voices == null || voices.isEmpty()) {
            return result;
        }
        String targetLang = "";
        if (languageTag != null && !languageTag.trim().isEmpty()) {
            targetLang = Locale.forLanguageTag(languageTag.trim()).getLanguage();
        }

        List<Voice> filtered = new ArrayList<>();
        for (Voice v : voices) {
            if (v == null || v.getLocale() == null) continue;
            if (!targetLang.isEmpty() && !targetLang.equalsIgnoreCase(v.getLocale().getLanguage())) {
                continue;
            }
            filtered.add(v);
        }
        // Sort: offline first, higher quality first, then name.
        Collections.sort(filtered, (a, b) -> {
            int netCmp = Boolean.compare(a.isNetworkConnectionRequired(), b.isNetworkConnectionRequired());
            if (netCmp != 0) return netCmp;
            int qualCmp = Integer.compare(b.getQuality(), a.getQuality());
            if (qualCmp != 0) return qualCmp;
            return a.getName().compareToIgnoreCase(b.getName());
        });

        for (int i = 0; i < filtered.size(); i++) {
            Voice v = filtered.get(i);
            Map<String, Object> item = new HashMap<>();
            item.put("name", v.getName());
            item.put("locale", v.getLocale().toLanguageTag());
            item.put("quality", v.getQuality());
            item.put("networkRequired", v.isNetworkConnectionRequired());
            item.put("label", formatVoiceLabel(v, i + 1));
            result.add(item);
        }
        return result;
    }

    private static String formatVoiceLabel(Voice voice, int index) {
        String qualityTag;
        if (voice.getQuality() >= Voice.QUALITY_VERY_HIGH) {
            qualityTag = "Very High";
        } else if (voice.getQuality() >= Voice.QUALITY_HIGH) {
            qualityTag = "High";
        } else if (voice.getQuality() >= Voice.QUALITY_NORMAL) {
            qualityTag = "Normal";
        } else {
            qualityTag = "Low";
        }
        String networkTag = voice.isNetworkConnectionRequired() ? "Online" : "Offline";
        return voice.getLocale().toLanguageTag() + " • " + qualityTag + " (" + networkTag + ") #" + index;
    }

    private synchronized void processNext() {
        if (!ttsReady || isSpeaking || queue.isEmpty()) {
            if (!isSpeaking && queue.isEmpty() && activeCallRingtone == null) {
                abandonAudioFocus();
                restoreRingVolumeIfNeeded();
                restoreVolumeIfNeeded();
                releaseWakeLock();
            }
            return;
        }

        GlobalSettings settings = repository.getGlobalSettings();
        if (DeviceStateHelper.getMediaVolumePercent(appContext) == 0) {
            if (settings.autoVolumeWhenMuted) {
                raiseVolumeIfMuted(settings.autoVolumeLevel);
            } else {
                QueueItem skipped = queue.pollFirst();
                if (skipped != null && skipped.recordHistory) {
                    repository.insertHistory(
                            skipped.packageName,
                            skipped.appName,
                            System.currentTimeMillis(),
                            skipped.mode,
                            "failed",
                            "media_volume_zero",
                            skipped.spokenText);
                    emitHistoryAdded();
                }
                processNext();
                return;
            }
        }

        QueueItem peek = queue.peekFirst();
        if (peek == null) return;
        boolean isCall = "call".equals(peek.mode);

        if (!requestAudioFocus() && !isCall) {
            DiagnosticsStore.increment(appContext, "audioFocusFailures");
            QueueItem failed = queue.pollFirst();
            if (failed != null && failed.recordHistory) {
                repository.insertHistory(
                        failed.packageName,
                        failed.appName,
                        System.currentTimeMillis(),
                        failed.mode,
                        "failed",
                        "audio_focus_denied",
                        failed.spokenText);
                emitHistoryAdded();
            }
            processNext();
            return;
        }

        QueueItem next = queue.pollFirst();
        if (next == null) return;

        applySpeechSettings(settings, next.speechRateOverride, next.speechPitchOverride);
        if ("call".equals(next.mode)) {
            duckRingVolumeIfPermitted();
        }
        acquireWakeLock();
        isSpeaking = true;
        DiagnosticsStore.increment(appContext, "attempted");
        activeUtterances.put(next.utteranceId, next);
        int code = tts.speak(next.spokenText, TextToSpeech.QUEUE_FLUSH, null, next.utteranceId);
        if (code != TextToSpeech.SUCCESS) {
            DiagnosticsStore.increment(appContext, "ttsErrors");
            activeUtterances.remove(next.utteranceId);
            isSpeaking = false;
            if (next.recordHistory) {
                repository.insertHistory(
                        next.packageName,
                        next.appName,
                        System.currentTimeMillis(),
                        next.mode,
                        "failed",
                        "tts_speak_failed",
                        next.spokenText);
                emitHistoryAdded();
            }
            processNext();
        }
    }

    private void handleUtteranceFinished(String utteranceId, boolean success, String errorCode) {
        QueueItem finished;
        int pauseMs;
        synchronized (this) {
            finished = activeUtterances.remove(utteranceId);
            isSpeaking = false;
            pauseMs = repository.getGlobalSettings().pauseBetweenMs;
        }
        if (finished != null && finished.recordHistory) {
            DiagnosticsStore.increment(appContext, success ? "spoken" : "ttsErrors");
            repository.insertHistory(
                    finished.packageName,
                    finished.appName,
                    System.currentTimeMillis(),
                    finished.mode,
                    success ? "spoken" : "failed",
                    errorCode,
                    finished.spokenText);
            emitHistoryAdded();
        }
        emitStateChanged();
        if (finished != null && "call".equals(finished.mode)) {
            synchronized (this) {
                restoreRingVolumeIfNeeded();
                if (queue.isEmpty()) {
                    abandonAudioFocus();
                }
            }
            if (success && finished.repeatUntilStopped
                    && finished.repeatCount < MAX_CALL_REPEATS
                    && !isInCellularCall()) {
                scheduleCallRepeat(finished);
            } else if (success) {
                playSilentCallRingIfNeeded();
            }
        }
        mainHandler.postDelayed(this::processNext, Math.max(0, pauseMs));
    }

    private boolean isInCellularCall() {
        return audioManager != null && audioManager.getMode() == AudioManager.MODE_IN_CALL;
    }

    private synchronized void scheduleCallRepeat(QueueItem finished) {
        cancelPendingCallRepeat();
        pendingRepeatKey = finished.notificationKey;
        pendingRepeatRunnable = () -> {
            synchronized (AnnouncementQueueManager.this) {
                pendingRepeatKey = null;
                pendingRepeatRunnable = null;
                if (isInCellularCall()) {
                    return;
                }
                enqueue(new QueueItem(
                        finished.notificationKey,
                        finished.packageName,
                        finished.appName,
                        finished.mode,
                        finished.spokenText,
                        finished.priority,
                        false,
                        finished.speechRateOverride,
                        finished.speechPitchOverride,
                        true,
                        finished.repeatCount + 1));
            }
        };
        mainHandler.postDelayed(pendingRepeatRunnable, CALL_REPEAT_DELAY_MS);
    }

    private synchronized void cancelPendingCallRepeat() {
        if (pendingRepeatRunnable != null) {
            mainHandler.removeCallbacks(pendingRepeatRunnable);
            pendingRepeatRunnable = null;
        }
        pendingRepeatKey = null;
    }

    private void duckRingVolumeIfPermitted() {
        if (audioManager == null || !DeviceStateHelper.hasNotificationPolicyAccess(appContext)) {
            return;
        }
        try {
            int current = audioManager.getStreamVolume(AudioManager.STREAM_RING);
            if (current > 1) {
                if (savedRingVolumeToRestore == null) {
                    savedRingVolumeToRestore = current;
                }
                int target = Math.max(1, Math.round(current * 0.5f));
                audioManager.setStreamVolume(AudioManager.STREAM_RING, target, 0);
            }
        } catch (SecurityException ignored) {
        }
    }

    private void restoreRingVolumeIfNeeded() {
        if (audioManager == null || savedRingVolumeToRestore == null) return;
        try {
            audioManager.setStreamVolume(AudioManager.STREAM_RING, savedRingVolumeToRestore, 0);
        } catch (SecurityException ignored) {
        } finally {
            savedRingVolumeToRestore = null;
        }
    }

    private synchronized void drainWithStatus(String status, String errorCode) {
        stopCallRing();
        if (tts != null && ttsReady) {
            tts.stop();
        }
        activeUtterances.clear();
        isSpeaking = false;
        abandonAudioFocus();
        restoreVolumeIfNeeded();
        releaseWakeLock();
        while (!queue.isEmpty()) {
            QueueItem item = queue.pollFirst();
            if (item != null && item.recordHistory) {
                repository.insertHistory(
                        item.packageName,
                        item.appName,
                        System.currentTimeMillis(),
                        item.mode,
                        status,
                        errorCode,
                        item.spokenText);
            }
        }
        emitHistoryAdded();
        emitStateChanged();
    }

    private void applySpeechSettings(GlobalSettings settings, double rateOverride, double pitchOverride) {
        if (tts == null) return;
        Locale locale = Locale.forLanguageTag(settings.speechLanguage);
        int langRes = tts.isLanguageAvailable(locale);
        if (langRes >= TextToSpeech.LANG_AVAILABLE) {
            tts.setLanguage(locale);
        }
        if (settings.speechVoice != null && !settings.speechVoice.isEmpty()) {
            Set<Voice> voices = tts.getVoices();
            if (voices != null) {
                for (Voice v : voices) {
                    if (v != null && settings.speechVoice.equals(v.getName())) {
                        tts.setVoice(v);
                        break;
                    }
                }
            }
        }
        double rate = rateOverride > 0.0 ? rateOverride : settings.speechRate;
        double pitch = pitchOverride > 0.0 ? pitchOverride : settings.speechPitch;
        tts.setSpeechRate((float) Math.max(0.5, Math.min(2.0, rate)));
        tts.setPitch((float) Math.max(0.5, Math.min(2.0, pitch)));
    }

    private boolean requestAudioFocus() {
        if (audioManager == null) return true;
        if (focusRequest == null) {
            AudioAttributes attrs = new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build();
            focusRequest = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(attrs)
                    .setOnAudioFocusChangeListener(focusChange -> {
                        if (focusChange == AudioManager.AUDIOFOCUS_LOSS
                                || (focusChange == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT && !isCallSpeaking())) {
                            stopCurrent();
                        }
                    })
                    .build();
        }
        return audioManager.requestAudioFocus(focusRequest) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED;
    }

    private synchronized boolean isCallSpeaking() {
        for (QueueItem item : activeUtterances.values()) {
            if ("call".equals(item.mode)) {
                return true;
            }
        }
        return false;
    }

    private synchronized void playSilentCallRingIfNeeded() {
        if (DeviceStateHelper.isInActiveCall(appContext)) return;
        String ringer = DeviceStateHelper.getRingerMode(appContext);
        String dnd = DeviceStateHelper.getDndMode(appContext);
        boolean systemRingMuted = !"normal".equals(ringer) || (!"off".equals(dnd) && !"unknown".equals(dnd));
        if (!systemRingMuted) return;

        try {
            stopCallRing();
            Uri ringUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE);
            if (ringUri == null) return;
            Ringtone ringtone = RingtoneManager.getRingtone(appContext, ringUri);
            if (ringtone == null) return;
            ringtone.setAudioAttributes(new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build());
            activeCallRingtone = ringtone;
            ringtone.play();
            mainHandler.postDelayed(stopRingRunnable, 2500L);
        } catch (Exception ignored) {
            stopCallRing();
        }
    }

    private synchronized void stopCallRing() {
        mainHandler.removeCallbacks(stopRingRunnable);
        if (activeCallRingtone != null) {
            try {
                if (activeCallRingtone.isPlaying()) {
                    activeCallRingtone.stop();
                }
            } catch (Exception ignored) {
            } finally {
                activeCallRingtone = null;
            }
            if (!isSpeaking && queue.isEmpty()) {
                restoreVolumeIfNeeded();
            }
        }
    }

    private void abandonAudioFocus() {
        if (audioManager != null && focusRequest != null) {
            audioManager.abandonAudioFocusRequest(focusRequest);
        }
    }

    private void raiseVolumeIfMuted(int volumePercent) {
        if (audioManager == null) return;
        try {
            int current = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC);
            if (current == 0) {
                if (savedVolumeToRestore == null) {
                    savedVolumeToRestore = current;
                }
                int max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
                float ratio = Math.max(0.1f, Math.min(1.0f, volumePercent / 100.0f));
                int target = Math.max(1, Math.round(max * ratio));
                audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0);
            }
        } catch (SecurityException ignored) {
        }
    }

    private void restoreVolumeIfNeeded() {
        if (audioManager == null || savedVolumeToRestore == null) return;
        try {
            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, savedVolumeToRestore, 0);
        } catch (SecurityException ignored) {
        } finally {
            savedVolumeToRestore = null;
        }
    }

    private void acquireWakeLock() {
        try {
            if (wakeLock == null) {
                PowerManager pm = (PowerManager) appContext.getSystemService(Context.POWER_SERVICE);
                if (pm != null) {
                    wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Notify:TtsWakeLock");
                    wakeLock.setReferenceCounted(false);
                }
            }
            if (wakeLock != null && !wakeLock.isHeld()) {
                wakeLock.acquire(30_000L);
            }
        } catch (Exception ignored) {
        }
    }

    private void releaseWakeLock() {
        try {
            if (wakeLock != null && wakeLock.isHeld()) {
                wakeLock.release();
            }
        } catch (Exception ignored) {
        }
    }

    private void emitHistoryAdded() {
        notifyListener("history_added");
    }

    private void emitStateChanged() {
        notifyListener("state_changed");
    }

    private void notifyListener(String type) {
        EventListener listener = this.eventListener;
        if (listener == null) return;
        Map<String, Object> event = new HashMap<>();
        event.put("type", type);
        event.put("isSpeaking", isSpeaking);
        event.put("queueSize", queue.size());
        mainHandler.post(() -> {
            EventListener current = this.eventListener;
            if (current != null) {
                current.onEvent(event);
            }
        });
    }
}
