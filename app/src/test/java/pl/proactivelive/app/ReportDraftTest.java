package pl.proactivelive.app;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertThrows;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

import java.io.IOException;
import java.util.concurrent.atomic.AtomicInteger;

public final class ReportDraftTest {
    @Test
    public void pustyOpisNieOtwieraPocztyAniNieCzytaLogow() {
        for (String text : new String[]{"", "  ", "\n\t\r", "\u00a0\u2003"}) {
            assertFalse(ReportDraft.hasDescription(text));
            assertThrows(IllegalArgumentException.class, () -> ReportDraft.prepare(text, true, () -> {
                throw new AssertionError("Nie należy pobierać logów dla pustego opisu");
            }));
        }
        assertTrue(ReportDraft.hasDescription("  ą\n"));
    }

    @Test
    public void bezLogowZostajeTylkoOpisNawetPrzyDlugimTekscie() throws Exception {
        for (String text : new String[]{"Zażółć + &\nTest", "Opis. ".repeat(4000)}) {
            ReportDraft draft = ReportDraft.prepare(text, false, () -> {
                throw new AssertionError("Nie należy pobierać wyłączonych logów");
            });
            assertEquals(text, draft.description());
            assertNull(draft.attachment());
        }
    }

    @Test
    public void logiSaOsobnymZalacznikiem() throws Exception {
        AtomicInteger reads = new AtomicInteger();
        byte[] logs = {1, 2, 3};
        ReportDraft draft = ReportDraft.prepare("Opis", true, () -> {
            reads.incrementAndGet();
            return logs;
        });
        assertEquals(1, reads.get());
        assertEquals("Opis", draft.description());
        assertArrayEquals(logs, draft.attachment());
        assertNull(ReportDraft.prepare("Opis", true, () -> new byte[0]).attachment());
    }

    @Test
    public void poBledzieOdczytuMoznaPrzejscDoPocztyBezLogow() throws Exception {
        var failure = new IOException("Test niedostępnego dziennika");
        assertThrows(IOException.class, () -> ReportDraft.prepare("Opis", true, () -> { throw failure; }));
        assertEquals("Opis", ReportDraft.prepare("Opis", false, () -> { throw failure; }).description());
    }
}
