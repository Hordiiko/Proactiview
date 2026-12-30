package pl.proactivelive.app;

import static org.junit.Assert.*;
import static pl.proactivelive.app.CallInterruptions.Reason.PHONE;
import static pl.proactivelive.app.CallInterruptions.Reason.TAB;

import java.util.List;
import org.junit.Test;

public final class CallInterruptionsTest {
    @Test public void transkrypcjaDomyslnieWMenuIDzialaniachBezDuplikatow() {
        var defaults = List.of("photo", "flashlight", "screen", "message", "model", "echo", "transcript");
        assertEquals(defaults, MainActivity.parseCallCommands(null, false));
        assertEquals(defaults, MainActivity.parseCallCommands("photo,flashlight,screen,message,model,echo", true));
        assertEquals(List.of("model", "transcript", "photo"),
                MainActivity.parseCallCommands("model,transcript,photo,transcript", true));
        assertEquals(List.of("transcript"), MainActivity.parseCallCommands("", true));
    }

    @Test public void usunietePolecenieTranskrypcjiNieWracaPoZapisie() {
        var menu = MainActivity.parseCallCommands("photo,model", true);
        var actions = MainActivity.parseCallCommands("transcript,microphone", true);
        assertTrue(menu.remove("transcript"));
        assertEquals(List.of("photo", "model"), MainActivity.parseCallCommands(String.join(",", menu), false));
        assertEquals(List.of("transcript", "microphone"), MainActivity.parseCallCommands(String.join(",", actions), false));
        assertTrue(MainActivity.parseCallCommands("", false).isEmpty());
    }

    @Test public void konfiguracjaOkularowPokazujeTylkoPotrzebneKroki() {
        for (Boolean granted : new Boolean[]{null, false, true}) {
            var disconnected = new MainActivity.GlassesControls(false, granted);
            assertTrue(disconnected.showInstructions());
            assertFalse(disconnected.showPermission());
            assertFalse(disconnected.showConfirmation());
            var linked = new MainActivity.GlassesControls(true, granted);
            assertFalse(linked.showInstructions());
            assertEquals(Boolean.FALSE.equals(granted), linked.showPermission());
            assertEquals(Boolean.TRUE.equals(granted), linked.showConfirmation());
        }
    }

    @Test public void wznowieniePoZmianieGlosuMaJedenSygnalTakzePoWycofaniuZmiany() {
        var cue = new CallSounds.ReadyCue();
        assertNull(cue.take(false, true, true));
        assertEquals(CallSounds.Cue.CONNECT, cue.take(true, true, true));
        assertNull(cue.take(true, true, true));
        for (boolean microphone : new boolean[]{true, false}) {
            cue.expectResume();
            cue.expectResume();
            assertNull(cue.take(false, microphone, false));
            if (microphone) assertNull(cue.take(true, true, false));
            assertEquals(CallSounds.Cue.SHAKE_ON, cue.take(true, microphone, microphone));
            assertNull(cue.take(true, true, true));
        }
        cue.expectConnection();
        assertEquals(CallSounds.Cue.CONNECT, cue.take(true, true, true));
    }

    @Test public void pierwszeWznowieniePrzedGotowosciaMikrofonuZastepujeSygnalStartu() {
        var cue = new CallSounds.ReadyCue();
        assertNull(cue.take(true, true, false));
        cue.expectResume();
        assertEquals(CallSounds.Cue.SHAKE_ON, cue.take(true, true, true));
        assertNull(cue.take(true, true, true));
    }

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
