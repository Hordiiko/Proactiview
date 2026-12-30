package pl.proactivelive.app;

import static org.junit.Assert.*;
import static pl.proactivelive.app.CallInterruptions.Reason.PHONE;
import static pl.proactivelive.app.CallInterruptions.Reason.TAB;

import java.util.List;
import org.junit.Test;

public final class CallInterruptionsTest {
    @Test public void gestMozeZdjacTylkoPauzeZakladki() {
        var state = new CallInterruptions();
        assertTrue(state.first(TAB, false));
        assertTrue(state.canToggleMedia());
        assertFalse(state.first(PHONE, true));
        assertFalse(state.canToggleMedia());
        assertFalse(state.last(PHONE));
        assertTrue(state.outsideCall());
        assertTrue(state.canToggleMedia());
        assertTrue(state.last(TAB));
        assertTrue(state.shouldResumeInputs());
    }

    @Test public void powrotNaStroneGlownaNieWznawiaPodczasTelefonu() {
        for (boolean phoneFirst : new boolean[]{true, false}) {
            for (boolean homeFirst : new boolean[]{true, false}) {
                var state = new CallInterruptions();
                assertTrue(state.first(phoneFirst ? PHONE : TAB, false));
                assertFalse(state.first(phoneFirst ? TAB : PHONE, true));
                assertTrue(state.outsideCall());
                assertFalse(state.last(homeFirst ? TAB : PHONE));
                assertFalse(state.shouldResumeInputs());
                assertTrue(state.active());
                assertTrue(state.last(homeFirst ? PHONE : TAB));
                assertTrue(state.shouldResumeInputs());
                assertFalse(state.active());
            }
        }
    }

    @Test public void zmianaZakladkiNieCofaPauzyRecznej() {
        var state = new CallInterruptions();
        assertTrue(state.first(TAB, true));
        assertFalse(state.first(TAB, true));
        assertTrue(state.last(TAB));
        assertFalse(state.shouldResumeInputs());
        assertFalse(state.last(TAB));
        assertTrue(state.first(TAB, false));
        assertTrue(state.last(TAB));
        assertTrue(state.shouldResumeInputs());
    }

    @Test public void przerwanieNiePozwalaDokonczycWypowiedzi() {
        var audio = new ResponsePause();
        byte[] speech = new byte[]{1, 23};
        assertTrue(audio.accept(speech, 100));
        audio.endReply();
        audio.pause(110);
        assertFalse(audio.accept(speech, 120));
        audio.resume();
        assertTrue(audio.accept(speech, 130));
    }

    @Test public void zmianaKolejnosciNieZastepujeAktywnegoModelu() {
        var current = new ActiveCall.Model("gemini", "", "Kore", true, "");
        var other = new ActiveCall.Model("openai", "", "marin", true, "");
        var updated = List.of(other, current);
        int index = ActiveCall.indexOfModel(updated, current.id());
        assertEquals(1, index);
        assertTrue(current.equals(updated.get(index)));
        assertEquals(-1, ActiveCall.indexOfModel(List.of(other), current.id()));
        assertFalse(current.equals(new ActiveCall.Model("gemini", "", "Puck", true, "")));
        assertFalse(current.equals(new ActiveCall.Model("gemini", "", "Kore", false, "")));
        assertFalse(current.equals(new ActiveCall.Model("gemini", "", "Kore", true, "Próba")));
    }
}
