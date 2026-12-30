package pl.proactivelive.app;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Zasada zapisu należy do rozmowy i pozostaje stała przy zmianie połączenia lub modelu. */
final class CallChanges {
    private final Map<Integer, HistoryStore.Entry> pending;

    CallChanges(boolean keepHistory) {
        pending = keepHistory ? new LinkedHashMap<>() : null;
    }

    boolean keepsHistory() {
        return pending != null;
    }

    void update(HistoryStore.Entry entry) {
        if (keepsHistory()) pending.put(entry.position(), entry);
    }

    List<HistoryStore.Entry> take() {
        if (!keepsHistory()) return List.of();
        List<HistoryStore.Entry> result = new ArrayList<>(pending.values());
        pending.clear();
        return result;
    }
}
