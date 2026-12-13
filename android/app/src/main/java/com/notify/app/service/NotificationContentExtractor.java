package com.notify.app.service;

import android.app.Notification;
import android.app.Person;
import android.os.Build;
import android.os.Bundle;
import android.os.Parcelable;

/**
 * Extracts title/sender and body text from Android Notification extras, including MessagingStyle.
 */
public final class NotificationContentExtractor {
    private NotificationContentExtractor() {}

    public static class ExtractedContent {
        public final String title;
        public final String text;

        public ExtractedContent(String title, String text) {
            this.title = title == null ? "" : title.trim();
            this.text = text == null ? "" : text.trim();
        }
    }

    public static ExtractedContent extract(Bundle extras) {
        if (extras == null) {
            return new ExtractedContent("", "");
        }

        // Try MessagingStyle first (WhatsApp, Telegram, Messages, etc.).
        Parcelable[] messages = extras.getParcelableArray(Notification.EXTRA_MESSAGES);
        if (messages != null && messages.length > 0) {
            Parcelable last = messages[messages.length - 1];
            if (last instanceof Bundle) {
                Bundle msgBundle = (Bundle) last;
                String msgText = charSeq(msgBundle.getCharSequence("text"));
                String sender = extractSender(msgBundle);
                String convTitle = charSeq(extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE));
                String extraTitle = charSeq(extras.getCharSequence(Notification.EXTRA_TITLE));
                boolean isGroupFlag = extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false);
                String resolvedTitle = resolveConversationTitle(isGroupFlag, convTitle, sender, extraTitle);
                if (!msgText.isEmpty() || !resolvedTitle.isEmpty()) {
                    return new ExtractedContent(resolvedTitle, msgText);
                }
            }
        }

        String title = charSeq(extras.getCharSequence(Notification.EXTRA_TITLE));
        if (title.isEmpty()) {
            title = charSeq(extras.getCharSequence(Notification.EXTRA_SUB_TEXT));
        }

        String text = charSeq(extras.getCharSequence(Notification.EXTRA_BIG_TEXT));
        if (text.isEmpty()) {
            text = charSeq(extras.getCharSequence(Notification.EXTRA_TEXT));
        }
        if (text.isEmpty()) {
            text = joinLines(extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES));
        }
        if (text.isEmpty()) {
            text = charSeq(extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT));
        }

        return new ExtractedContent(title, text);
    }

    static String resolveConversationTitle(
            boolean isGroupFlag,
            String convTitle,
            String sender,
            String extraTitle) {
        String safeConv = convTitle == null ? "" : convTitle.trim();
        String safeSender = sender == null ? "" : sender.trim();
        String safeExtra = extraTitle == null ? "" : extraTitle.trim();
        boolean isGroup = isGroupFlag
                || (!safeConv.isEmpty()
                        && !safeSender.isEmpty()
                        && !safeConv.equals(safeSender)
                        && !safeSender.equals(safeExtra));
        if (isGroup) {
            if (!safeConv.isEmpty()) return safeConv;
            if (!safeExtra.isEmpty()) return safeExtra;
            return safeSender;
        }
        if (!safeSender.isEmpty()) return safeSender;
        if (!safeExtra.isEmpty()) return safeExtra;
        return safeConv;
    }

    private static String extractSender(Bundle msgBundle) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Object personObj = msgBundle.get("sender_person");
            if (personObj instanceof Person) {
                CharSequence name = ((Person) personObj).getName();
                if (name != null && name.length() > 0) {
                    return name.toString().trim();
                }
            }
        }
        return charSeq(msgBundle.getCharSequence("sender"));
    }

    private static String joinLines(CharSequence[] lines) {
        if (lines == null || lines.length == 0) return "";
        StringBuilder sb = new StringBuilder();
        for (CharSequence line : lines) {
            if (line != null && line.length() > 0) {
                if (sb.length() > 0) sb.append(" ");
                sb.append(line.toString().trim());
            }
        }
        return sb.toString();
    }

    private static String charSeq(CharSequence cs) {
        return cs == null ? "" : cs.toString().trim();
    }
}
