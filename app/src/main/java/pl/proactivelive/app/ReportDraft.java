package pl.proactivelive.app;

import java.util.concurrent.Callable;

/** Opis trafia do treści wiadomości, opcjonalny dziennik tylko do załącznika. */
record ReportDraft(String description, byte[] attachment) {
    static boolean hasDescription(CharSequence text) {
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            if (!Character.isWhitespace(c) && !Character.isSpaceChar(c)) return true;
        }
        return false;
    }

    static ReportDraft prepare(String description, boolean includeLogs, Callable<byte[]> readLogs) throws Exception {
        if (!hasDescription(description)) throw new IllegalArgumentException("Brak opisu problemu");
        byte[] logs = includeLogs ? readLogs.call() : null;
        return new ReportDraft(description, logs == null || logs.length == 0 ? null : logs);
    }
}
