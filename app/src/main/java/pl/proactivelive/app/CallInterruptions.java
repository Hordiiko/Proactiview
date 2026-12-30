package pl.proactivelive.app;

import java.util.EnumSet;

/** Zdarzenia telefonu i zakładek mogą kończyć się w dowolnej kolejności. */
final class CallInterruptions {
    enum Reason { PHONE, TAB }
    private final EnumSet<Reason> reasons = EnumSet.noneOf(Reason.class);
    private boolean ownsPause;

    boolean active() { return !reasons.isEmpty(); }
    boolean ownsPause() { return active() && ownsPause; }
    boolean outsideCall() { return reasons.contains(Reason.TAB); }
    boolean canToggleMedia() { return !reasons.contains(Reason.PHONE); }

    boolean first(Reason reason, boolean alreadyPaused) {
        if (!reasons.add(reason) || reasons.size() != 1) return false;
        ownsPause = !alreadyPaused;
        return true;
    }

    boolean last(Reason reason) {
        return reasons.remove(reason) && reasons.isEmpty();
    }

    boolean shouldResumeInputs() { return !active() && ownsPause; }
}
