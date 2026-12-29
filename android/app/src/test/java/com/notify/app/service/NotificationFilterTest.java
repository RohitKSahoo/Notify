package com.notify.app.service;

import com.notify.app.data.AppRule;
import com.notify.app.data.GlobalSettings;
import com.notify.app.data.ScheduleRule;

import org.junit.Test;

import java.util.Arrays;
import java.util.Calendar;
import java.util.Collections;

import static org.junit.Assert.*;

public class NotificationFilterTest {
    private static final String SELF_PKG = "com.notify.app";
    private static final String WHATSAPP = "com.whatsapp";

    private AppRule enabledRule(String mode) {
        return new AppRule(WHATSAPP, "WhatsApp", true, mode, false, 0, "", 0L);
    }

    private Calendar calAt(int dayOfWeek, int hour, int minute) {
        Calendar c = Calendar.getInstance();
        c.set(Calendar.DAY_OF_WEEK, dayOfWeek);
        c.set(Calendar.HOUR_OF_DAY, hour);
        c.set(Calendar.MINUTE, minute);
        return c;
    }

    @Test
    public void formatsAllThreeAnnouncementModes() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        NotificationFilter.FilterResult appOnly = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hello", "",
                settings, enabledRule("app_only"), Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal);
        assertTrue(appOnly.allowed);
        assertEquals("You have received a notification from WhatsApp.", appOnly.spokenText);

        NotificationFilter.FilterResult appTitle = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hello", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", 20_000L, cal);
        assertTrue(appTitle.allowed);
        assertEquals("WhatsApp notification. Rahul", appTitle.spokenText);

        NotificationFilter.FilterResult full = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Are you coming?", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 40_000L, cal);
        assertTrue(full.allowed);
        assertEquals("WhatsApp. Rahul. Are you coming?", full.spokenText);
    }

    @Test
    public void blocksSelfUnselectedPausedAndEmpty() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        assertFalse(filter.evaluate(SELF_PKG, SELF_PKG, "Notify", "T", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal).allowed);

        assertFalse(filter.evaluate(SELF_PKG, "com.other", "Other", "T", "B", "",
                settings, null, Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal).allowed);

        settings.isPaused = true;
        assertEquals("paused", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "T", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal).rejectReason);

        settings.isPaused = false;
        assertEquals("empty_content", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "", "", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal).rejectReason);
    }

    @Test
    public void respectsSilentDndAndPrivateAudio() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        settings.onlyWhenLocked = false;
        settings.announceInSilent = false;
        settings.announceInDnd = false;
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        assertEquals("silent_blocked", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "A", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "silent", "off", "speaker", 1000L, cal).rejectReason);

        assertEquals("dnd_blocked", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "A", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "priority", "speaker", 1000L, cal).rejectReason);

        settings.announceInSilent = true;
        settings.bluetoothPreference = "private_only";
        assertEquals("private_audio_required", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "A", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "silent", "off", "speaker", 1000L, cal).rejectReason);

        assertTrue(filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "A", "B", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "silent", "off", "bluetooth", 1000L, cal).allowed);
    }

    @Test
    public void suppressesDuplicatesWithinWindow() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        settings.duplicateFilterDuration = 10;
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        assertTrue(filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "Hi", "Msg", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 1000L, cal).allowed);

        assertEquals("duplicate", filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "Hi", "Msg", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 5000L, cal).rejectReason);

        assertTrue(filter.evaluate(SELF_PKG, WHATSAPP, "WhatsApp", "Hi", "Msg", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", 12_000L, cal).allowed);
    }

    @Test
    public void evaluatesMidnightCrossingAndPerAppSchedules() {
        ScheduleRule nightGlobal = new ScheduleRule(
                1, "Night", 22 * 60, 7 * 60, "1,2,3,4,5,6,7", true, "");
        ScheduleRule morningWhatsapp = new ScheduleRule(
                2, "WA Morning", 8 * 60, 12 * 60, String.valueOf(Calendar.TUESDAY), true, WHATSAPP);

        assertTrue(NotificationFilter.isWithinActiveSchedule(
                Collections.singletonList(nightGlobal), "", calAt(Calendar.MONDAY, 23, 30)));
        assertTrue(NotificationFilter.isWithinActiveSchedule(
                Collections.singletonList(nightGlobal), "", calAt(Calendar.TUESDAY, 6, 45)));
        assertFalse(NotificationFilter.isWithinActiveSchedule(
                Collections.singletonList(nightGlobal), "", calAt(Calendar.TUESDAY, 15, 0)));

        // Per-app schedule overrides global schedule for WHATSAPP
        assertTrue(NotificationFilter.isWithinActiveSchedule(
                Arrays.asList(nightGlobal, morningWhatsapp), WHATSAPP, calAt(Calendar.TUESDAY, 9, 0)));
        assertFalse(NotificationFilter.isWithinActiveSchedule(
                Arrays.asList(nightGlobal, morningWhatsapp), WHATSAPP, calAt(Calendar.TUESDAY, 23, 0)));
    }

    @Test
    public void resolvesGroupNameForGroupsAndSenderForPersonalMessages() {
        assertEquals("College Group",
                NotificationContentExtractor.resolveConversationTitle(true, "College Group", "Rahul", "College Group: Rahul"));
        assertEquals("College Group",
                NotificationContentExtractor.resolveConversationTitle(false, "College Group", "Rahul", ""));
        assertEquals("Rahul",
                NotificationContentExtractor.resolveConversationTitle(false, "", "Rahul", "Rahul"));
        assertEquals("Rahul",
                NotificationContentExtractor.resolveConversationTitle(false, "Rahul", "Rahul", "Rahul"));
    }

    @Test
    public void formatsCellularAndVoipCallAnnouncements() {
        assertEquals("Incoming call from Mom.",
                NotifyCallScreeningService.formatCallAnnouncement(true, "Mom"));
        assertEquals("Incoming call.",
                NotifyCallScreeningService.formatCallAnnouncement(false, "Mom"));
        assertEquals("Incoming WhatsApp audio call from Rahul.",
                NotifyListenerService.formatVoipCallAnnouncement("WhatsApp", true, "Rahul", false));
        assertEquals("Incoming WhatsApp video call from Rahul.",
                NotifyListenerService.formatVoipCallAnnouncement("WhatsApp", true, "Rahul", true));
        assertEquals("Incoming Instagram video call.",
                NotifyListenerService.formatVoipCallAnnouncement("Instagram", false, "Rahul", true));
    }

    @Test
    public void onlyWhenLockedRejectsUnlockedAndBypassesSilentAndDndWhenLocked() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        settings.onlyWhenLocked = true;
        settings.announceInSilent = false;
        settings.announceInDnd = false;
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        // Unlocked -> rejected
        NotificationFilter.FilterResult unlocked = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hi", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", false, 1000L, cal);
        assertFalse(unlocked.allowed);
        assertEquals("device_unlocked", unlocked.rejectReason);

        // Locked + Silent (even with announceInSilent = false) -> allowed
        NotificationFilter.FilterResult lockedSilent = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hi 1", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "silent", "off", "speaker", true, 2000L, cal);
        assertTrue(lockedSilent.allowed);

        // Locked + Strict DND (even with announceInDnd = false) -> allowed
        NotificationFilter.FilterResult lockedDnd = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hi 2", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "silent", "none", "speaker", true, 3000L, cal);
        assertTrue(lockedDnd.allowed);

        // When onlyWhenLocked = false, unlocked obeys Silent/DND blocks
        settings.onlyWhenLocked = false;
        NotificationFilter.FilterResult unlockedDnd = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Hi 3", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "priority", "speaker", false, 4000L, cal);
        assertFalse(unlockedDnd.allowed);
        assertEquals("dnd_blocked", unlockedDnd.rejectReason);
    }

    @Test
    public void globalSettingsRoundTripsLockAndKeepAliveFlags() {
        GlobalSettings s = new GlobalSettings();
        s.onlyWhenLocked = false;
        s.keepAliveEnabled = false;
        s.autoVolumeWhenMuted = true;
        s.autoVolumeLevel = 75;
        s.speechVoice = "en-us-x-tpf-local";
        s.announceCalls = true;
        s.announceCallerName = false;

        GlobalSettings restored = GlobalSettings.fromMap(s.toMap());
        assertFalse(restored.onlyWhenLocked);
        assertFalse(restored.keepAliveEnabled);
        assertTrue(restored.autoVolumeWhenMuted);
        assertEquals(75, restored.autoVolumeLevel);
        assertEquals("en-us-x-tpf-local", restored.speechVoice);
        assertTrue(restored.announceCalls);
        assertFalse(restored.announceCallerName);
    }

    @Test
    public void resolveConversationTitleHandlesInstagramAccountVsGroupChats() {
        // Multi-account DM (e.g. Instagram): isGroupFlag=false, convTitle=own account, sender=other user
        assertEquals("Rahul",
                NotificationContentExtractor.resolveConversationTitle(
                        false, "my_ig_account", "Rahul", "Rahul"));
        // 1-on-1 DM when sender is missing falls back to extraTitle before convTitle
        assertEquals("Rahul",
                NotificationContentExtractor.resolveConversationTitle(
                        false, "my_ig_account", "", "Rahul"));
        // Group chat (isGroupFlag=true) uses group conversation title
        assertEquals("College Friends",
                NotificationContentExtractor.resolveConversationTitle(
                        true, "College Friends", "Rahul", "College Friends"));
    }

    @Test
    public void filtersReactionsDeletedAndSyncPlaceholders() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        assertEquals("noise_or_reaction", filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "WhatsApp", "Checking for new messages", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 1000L, cal).rejectReason);

        assertEquals("noise_or_reaction", filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "Reacted ❤️ to \"Hey\"", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 2000L, cal).rejectReason);

        assertEquals("noise_or_reaction", filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul", "This message was deleted", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 3000L, cal).rejectReason);
    }

    @Test
    public void includesEmailSubjectInAppTitleModeAndSanitizesSensitivePlaceholder() {
        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        NotificationFilter.FilterResult gmail = filter.evaluate(
                SELF_PKG, "com.google.android.gm", "Gmail", "John Doe",
                "Meeting tomorrow Hi team, let's meet at 10am", "Meeting tomorrow", "",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 1000L, cal);
        assertTrue(gmail.allowed);
        assertEquals("Gmail notification. John Doe. Meeting tomorrow", gmail.spokenText);

        NotificationFilter.FilterResult redacted = filter.evaluate(
                SELF_PKG, WHATSAPP, "WhatsApp", "Rahul",
                "Sensitive notification content hidden", "", "",
                settings, enabledRule("full"), Collections.emptyList(),
                "normal", "off", "speaker", true, 2000L, cal);
        assertTrue(redacted.allowed);
        assertEquals("WhatsApp. Rahul", redacted.spokenText);

        assertTrue(NotificationContentExtractor.isGenericCountSummary("3 new messages"));
        assertFalse(NotificationContentExtractor.isGenericCountSummary("Meeting at 3pm"));
    }

    @Test
    public void updateCheckJobDeduplicatesNotifiedAndSkippedVersions() {
        assertTrue(UpdateCheckJobService.shouldNotify("1.0.0", "1.0.1", "", ""));
        assertFalse(UpdateCheckJobService.shouldNotify("1.0.0", "1.0.1", "", "1.0.1"));
        assertFalse(UpdateCheckJobService.shouldNotify("1.0.0", "1.0.1", "1.0.1", ""));
        assertTrue(UpdateCheckJobService.shouldNotify("1.0.0", "1.0.2", "1.0.1", "1.0.1"));
        assertFalse(UpdateCheckJobService.shouldNotify("1.0.2", "1.0.1", "", ""));
        assertFalse(UpdateCheckJobService.shouldNotify("1.0.0", "invalid", "", ""));
    }

    @Test
    public void extractCallInfoDetectsVideoFromExtraTextAndActions() {
        assertTrue(NotificationContentExtractor.isVideoCall(true, "", null));
        assertTrue(NotificationContentExtractor.isVideoCall(false, "Incoming WhatsApp video call", null));
        assertTrue(NotificationContentExtractor.isVideoCall(false, "", new CharSequence[]{"Decline", "Answer Video"}));
        assertFalse(NotificationContentExtractor.isVideoCall(false, "Incoming voice call", new CharSequence[]{"Decline", "Answer"}));
    }

    @Test
    public void evaluateContextGateSupportsPerAppTriggerOverrides() {
        GlobalSettings settings = new GlobalSettings();
        settings.onlyWhenLocked = true;
        settings.bluetoothPreference = "any";
        settings.announceInSilent = false;
        settings.announceInDnd = false;

        // Inherit locked_only blocks when unlocked
        assertEquals("device_unlocked",
                NotificationFilter.evaluateContextGate("inherit", settings, "normal", "off", "bluetooth", false));
        // Per-app headphones_only allows when unlocked on bluetooth/wired, blocks on speaker
        assertEquals("",
                NotificationFilter.evaluateContextGate("headphones_only", settings, "silent", "priority", "bluetooth", false));
        assertEquals("",
                NotificationFilter.evaluateContextGate("headphones_only", settings, "normal", "off", "wired", false));
        assertEquals("private_audio_required",
                NotificationFilter.evaluateContextGate("headphones_only", settings, "normal", "off", "speaker", true));
        // Per-app always bypasses lock, silent, DND, and speaker
        assertEquals("",
                NotificationFilter.evaluateContextGate("always", settings, "silent", "priority", "speaker", false));
        // Global headphones_only + also require locked
        settings.bluetoothPreference = "private_only";
        settings.onlyWhenLocked = true;
        assertEquals("private_audio_required",
                NotificationFilter.evaluateContextGate("inherit", settings, "normal", "off", "speaker", true));
        assertEquals("device_unlocked",
                NotificationFilter.evaluateContextGate("inherit", settings, "normal", "off", "bluetooth", false));
        assertEquals("",
                NotificationFilter.evaluateContextGate("inherit", settings, "silent", "priority", "bluetooth", true));
    }

    @Test
    public void extractsInstagramMultiAccountSenderAndRespectsIncludeAccountSetting() {
        String[] dmParts = NotificationContentExtractor.resolveConversationParts(
                false, "rohitksahoo.exe", "Saswat Mohanty", "rohitksahoo.exe: Saswat Mohanty");
        assertEquals("Saswat Mohanty", dmParts[0]);
        assertEquals("rohitksahoo.exe", dmParts[1]);

        String[] grpParts = NotificationContentExtractor.resolveConversationParts(
                true, "Tech Team", "Siba", "Tech Team: Siba");
        assertEquals("Tech Team", grpParts[0]);
        assertEquals("", grpParts[1]);

        NotificationFilter filter = new NotificationFilter();
        GlobalSettings settings = new GlobalSettings();
        settings.onlyWhenLocked = false;
        Calendar cal = calAt(Calendar.MONDAY, 10, 0);

        settings.includeAccountName = false;
        NotificationFilter.FilterResult defaultRes = filter.evaluate(
                SELF_PKG, "com.instagram.android", "Instagram",
                dmParts[0], "Hey", "", dmParts[1], "msg",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 1000L, cal);
        assertTrue(defaultRes.allowed);
        assertEquals("Instagram notification. Saswat Mohanty", defaultRes.spokenText);

        settings.includeAccountName = true;
        NotificationFilter.FilterResult withAcctRes = filter.evaluate(
                SELF_PKG, "com.instagram.android", "Instagram",
                dmParts[0], "Hey", "", dmParts[1], "msg",
                settings, enabledRule("app_title"), Collections.emptyList(),
                "normal", "off", "speaker", true, 20_000L, cal);
        assertTrue(withAcctRes.allowed);
        assertEquals("Instagram on rohitksahoo.exe notification. Saswat Mohanty", withAcctRes.spokenText);
    }
}
