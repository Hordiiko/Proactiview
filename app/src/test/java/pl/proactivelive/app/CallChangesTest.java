package pl.proactivelive.app;

import static org.junit.Assert.*;

import org.junit.Test;

import java.util.List;

public final class CallChangesTest {
    @Test
    public void privateCallNeverQueuesUserOrModelTextEvenAfterSubsequentTurns() {
        CallChanges changes = new CallChanges(false);
        assertFalse(changes.keepsHistory());
        changes.update(new HistoryStore.Entry(0, false, "Test"));
        changes.update(new HistoryStore.Entry(1, true, "Odpowiedź"));
        assertTrue(changes.take().isEmpty());
        changes.update(new HistoryStore.Entry(2, false, "Następne pytanie"));
        assertTrue(changes.take().isEmpty());
    }

    @Test
    public void ordinaryCallRetainsLatestVersionOfEachTurnAndClearsPendingWrites() {
        CallChanges changes = new CallChanges(true);
        assertTrue(changes.keepsHistory());
        changes.update(new HistoryStore.Entry(0, false, "Te"));
        HistoryStore.Entry input = new HistoryStore.Entry(0, false, "Test");
        HistoryStore.Entry output = new HistoryStore.Entry(1, true, "Odpowiedź");
        changes.update(input);
        changes.update(output);
        assertEquals(List.of(input, output), changes.take());
        assertTrue(changes.take().isEmpty());
    }
}
