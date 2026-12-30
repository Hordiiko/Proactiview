package pl.proactivelive.app;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import java.util.Arrays;
import org.junit.Test;

public final class ResponsePauseTest {
    private final ResponsePause pause = new ResponsePause();
    private final byte[] speech = new byte[9600];
    private final byte[] silence = new byte[9600];

    public ResponsePauseTest() {
        Arrays.fill(speech, (byte) 8);
    }

    @Test public void pauseBeforeSpeechBlocksNewRepliesUntilResumed() {
        pause.pause(100);
        assertFalse(pause.accept(speech, 150));
        pause.resume();
        assertTrue(pause.accept(speech, 200));
    }

    @Test public void currentSpeechContinuesUntilReplyEnds() {
        assertTrue(pause.accept(speech, 1000));
        pause.pause(1050);
        assertTrue(pause.accept(speech, 1200));
        pause.endReply();
        assertFalse(pause.accept(speech, 1400));
        assertFalse(pause.acceptsReply());
    }

    @Test public void continuousDuplexSilenceClosesTheCurrentReply() {
        pause.accept(speech, 1000);
        pause.pause(1050);
        assertTrue(pause.accept(silence, 1200));
        assertTrue(pause.accept(silence, 1400));
        assertFalse(pause.accept(silence, 1600));
        assertFalse(pause.accept(speech, 1800));
    }

    @Test public void briefBreathDoesNotEndSpeech() {
        pause.accept(speech, 1000);
        pause.pause(1050);
        assertTrue(pause.accept(silence, 1200));
        assertTrue(pause.accept(speech, 1400));
        assertFalse(pause.accept(speech, 2400));
    }
}
