package com.notify.app.service;

import android.app.Notification;
import android.app.Person;
import android.os.Build;
import android.os.Bundle;
import android.os.Parcelable;

import java.util.Locale;

/**
 * Extracts title/sender and body text from Android Notification extras, including MessagingStyle and CallStyle.
 */
public final class NotificationContentExtractor {
    private NotificationContentExtractor() {}

    public static class ExtractedContent {
        public final String title;
        public final String text;
        public final String subject;
        public final String accountName;
        public final boolean isSelfOnly;

        public ExtractedContent(String title, String text) {
            this(title, text, "", "", false);
        }

        public ExtractedContent(String title, String text, String subject, boolean isSelfOnly) {
            this(title, text, subject, "", isSelfOnly);
        }

        public ExtractedContent(
                String title,
                String text,
                String subject,
                String accountName,
                boolean isSelfOnly) {
            this.title = title == null ? "" : title.trim();
            this.text = text == null ? "" : text.trim();
            this.subject = subject == null ? "" : subject.trim();
            this.accountName = accountName == null ? "" : accountName.trim();
            this.isSelfOnly = isSelfOnly;
        }
    }

    public static ExtractedContent extract(Bundle extras) {
        if (extras == null) {
            return new ExtractedContent("", "", "", false);
        }

        // Try MessagingStyle first (WhatsApp, Telegram, Instagram, Slack, Messages, etc.).
        Parcelable[] messages = extras.getParcelableArray(Notification.EXTRA_MESSAGES);
        if (messages != null && messages.length > 0) {
            String selfKey = extractSelfKey(extras);
            String selfName = extractSelfName(extras);
            Bundle latestIncoming = null;
            boolean sawAnyMessage = false;

            for (int i = messages.length - 1; i >= 0; i--) {
                if (!(messages[i] instanceof Bundle)) continue;
                sawAnyMessage = true;
                Bundle msgBundle = (Bundle) messages[i];
                if (!isSelfMessage(msgBundle, selfKey, selfName)) {
                    latestIncoming = msgBundle;
                    break;
                }
            }

            if (sawAnyMessage && latestIncoming == null) {
                return new ExtractedContent("", "", "", true);
            }

            if (latestIncoming != null) {
                String msgText = normalizeWhitespace(charSeq(latestIncoming.getCharSequence("text")));
                String sender = extractSender(latestIncoming);
                String convTitle = charSeq(extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE));
                String extraTitle = charSeq(extras.getCharSequence(Notification.EXTRA_TITLE));
                boolean isGroupFlag = extras.getBoolean(Notification.EXTRA_IS_GROUP_CONVERSATION, false);
                String[] resolved = resolveConversationParts(isGroupFlag, convTitle, sender, extraTitle);
                if (!msgText.isEmpty() || !resolved[0].isEmpty()) {
                    return new ExtractedContent(resolved[0], msgText, "", resolved[1], false);
                }
            }
        }

        String title = charSeq(extras.getCharSequence(Notification.EXTRA_TITLE));
        if (title.isEmpty()) {
            title = charSeq(extras.getCharSequence(Notification.EXTRA_SUB_TEXT));
        }

        String extraText = normalizeWhitespace(charSeq(extras.getCharSequence(Notification.EXTRA_TEXT)));
        String bigText = normalizeWhitespace(charSeq(extras.getCharSequence(Notification.EXTRA_BIG_TEXT)));
        CharSequence[] textLines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES);
        String latestLine = lastLine(textLines);

        String text;
        if (!latestLine.isEmpty() && (extraText.isEmpty() || isGenericCountSummary(extraText))) {
            text = latestLine;
            if (isGenericCountSummary(title)) {
                title = "";
            }
        } else if (!bigText.isEmpty()) {
            text = bigText;
        } else if (!extraText.isEmpty()) {
            text = extraText;
        } else if (!latestLine.isEmpty()) {
            text = latestLine;
        } else {
            text = normalizeWhitespace(charSeq(extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT)));
        }

        // For emails (BigTextStyle), EXTRA_TEXT holds the subject while EXTRA_BIG_TEXT holds the body.
        String subject = !extraText.isEmpty() && !isGenericCountSummary(extraText) ? extraText : "";
        return new ExtractedContent(title, text, subject, false);
    }

    static boolean isGenericCountSummary(String value) {
        if (value == null) return false;
        String lower = value.trim().toLowerCase();
        return lower.matches("^\\d+\\s+new\\s+(message|messages|email|emails|chat|chats|notification|notifications)$");
    }

    static String normalizeWhitespace(String value) {
        if (value == null) return "";
        return value.replaceAll("\\s+", " ").trim();
    }

    private static String extractSelfKey(Bundle extras) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Object selfObj = extras.get(Notification.EXTRA_MESSAGING_PERSON);
            if (selfObj instanceof Person) {
                String key = ((Person) selfObj).getKey();
                return key == null ? "" : key.trim();
            }
        }
        return "";
    }

    private static String extractSelfName(Bundle extras) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Object selfObj = extras.get(Notification.EXTRA_MESSAGING_PERSON);
            if (selfObj instanceof Person) {
                CharSequence name = ((Person) selfObj).getName();
                if (name != null && name.length() > 0) {
                    return name.toString().trim();
                }
            }
        }
        @SuppressWarnings("deprecation")
        String legacy = charSeq(extras.getCharSequence(Notification.EXTRA_SELF_DISPLAY_NAME));
        return legacy;
    }

    private static boolean isSelfMessage(Bundle msgBundle, String selfKey, String selfName) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Object personObj = msgBundle.get("sender_person");
            if (personObj instanceof Person) {
                Person p = (Person) personObj;
                if (!selfKey.isEmpty() && selfKey.equals(p.getKey() == null ? "" : p.getKey().trim())) {
                    return true;
                }
                CharSequence pName = p.getName();
                if (!selfName.isEmpty() && pName != null && selfName.equalsIgnoreCase(pName.toString().trim())) {
                    return true;
                }
            }
        }
        String sender = charSeq(msgBundle.getCharSequence("sender"));
        return !selfName.isEmpty() && !sender.isEmpty() && selfName.equalsIgnoreCase(sender);
    }

    private static String lastLine(CharSequence[] lines) {
        if (lines == null || lines.length == 0) return "";
        for (int i = lines.length - 1; i >= 0; i--) {
            if (lines[i] != null && lines[i].length() > 0) {
                String trimmed = normalizeWhitespace(lines[i].toString());
                if (!trimmed.isEmpty()) return trimmed;
            }
        }
        return "";
    }

    static String resolveConversationTitle(
            boolean isGroupFlag,
            String convTitle,
            String sender,
            String extraTitle) {
        return resolveConversationParts(isGroupFlag, convTitle, sender, extraTitle)[0];
    }

    /**
     * Returns {displayTitle, receivingAccountName}.
     * Distinguishes real group chats from multi-account DM prefixes (e.g. Instagram "<acct>: <sender>").
     */
    static String[] resolveConversationParts(
            boolean isGroupFlag,
            String convTitle,
            String sender,
            String extraTitle) {
        String safeConv = convTitle == null ? "" : convTitle.trim();
        String safeSender = sender == null ? "" : sender.trim();
        String safeExtra = extraTitle == null ? "" : extraTitle.trim();

        boolean isMultiAccountDm = !isGroupFlag
                && !safeConv.isEmpty()
                && !safeSender.isEmpty()
                && !safeConv.equals(safeSender)
                && safeExtra.startsWith(safeConv + ":");
        if (isMultiAccountDm) {
            return new String[]{safeSender, safeConv};
        }

        boolean isGroup = isGroupFlag
                || (!safeConv.isEmpty()
                        && !safeSender.isEmpty()
                        && !safeConv.equals(safeSender)
                        && !safeSender.equals(safeExtra));
        if (isGroup) {
            if (!safeConv.isEmpty()) return new String[]{safeConv, ""};
            if (!safeExtra.isEmpty()) return new String[]{safeExtra, ""};
            return new String[]{safeSender, ""};
        }
        if (!safeSender.isEmpty()) return new String[]{safeSender, ""};
        if (!safeExtra.isEmpty()) return new String[]{safeExtra, ""};
        return new String[]{safeConv, ""};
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

    public static class CallInfo {
        public final String callerName;
        public final boolean isVideo;
        public final int callType; // 1=incoming, 2=ongoing, 3=screening, -1=unknown

        public CallInfo(String callerName, boolean isVideo, int callType) {
            this.callerName = callerName == null ? "" : callerName.trim();
            this.isVideo = isVideo;
            this.callType = callType;
        }
    }

    public static CallInfo extractCallInfo(Notification notification) {
        if (notification == null) {
            return new CallInfo("", false, -1);
        }
        CharSequence[] actionTitles = null;
        if (notification.actions != null && notification.actions.length > 0) {
            actionTitles = new CharSequence[notification.actions.length];
            for (int i = 0; i < notification.actions.length; i++) {
                actionTitles[i] = notification.actions[i] != null
                        ? notification.actions[i].title
                        : null;
            }
        }
        return extractCallInfo(notification.extras, actionTitles);
    }

    static CallInfo extractCallInfo(Bundle extras, CharSequence[] actionTitles) {
        if (extras == null) {
            return new CallInfo("", false, -1);
        }
        int callType = extras.getInt("android.callType", -1);
        String callerName = "";
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            Object personObj = extras.get("android.callPerson");
            if (personObj instanceof Person) {
                CharSequence name = ((Person) personObj).getName();
                if (name != null && name.length() > 0) {
                    callerName = name.toString().trim();
                }
            }
        }
        if (callerName.isEmpty()) {
            callerName = charSeq(extras.getCharSequence(Notification.EXTRA_TITLE));
        }

        boolean isVideo = isVideoCall(
                extras.getBoolean("android.callIsVideo", false),
                charSeq(extras.getCharSequence(Notification.EXTRA_TEXT)),
                actionTitles);
        return new CallInfo(callerName, isVideo, callType);
    }

    static boolean isVideoCall(boolean isVideoExtra, String extraText, CharSequence[] actionTitles) {
        if (isVideoExtra) return true;
        if (extraText != null && extraText.toLowerCase(Locale.ROOT).contains("video")) {
            return true;
        }
        if (actionTitles != null) {
            for (CharSequence t : actionTitles) {
                if (t != null && t.toString().toLowerCase(Locale.ROOT).contains("video")) {
                    return true;
                }
            }
        }
        return false;
    }

    private static String charSeq(CharSequence cs) {
        return cs == null ? "" : cs.toString().trim();
    }
}
