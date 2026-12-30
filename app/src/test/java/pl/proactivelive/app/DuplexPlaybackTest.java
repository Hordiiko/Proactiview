package pl.proactivelive.app;

import static org.junit.Assert.*;
import org.junit.Test;

public final class DuplexPlaybackTest {
    @Test public void mierzyDaneWKolejceIOdtwarzaczu() {
        assertEquals(12_000, DuplexPlayback.queuedBytes(7200, 9600, 7200, 4800));
        assertEquals(7200, DuplexPlayback.queuedBytes(7200, 0, 4500, 4800));
        assertEquals(16_800, DuplexPlayback.queuedBytes(7200, 96_000, 0, 4800));
    }

    @Test public void tylkoNadmiarCiszyBezUtratyMowy() {
        byte[] audio = new byte[1920];
        assertEquals(0, DuplexPlayback.excessSilence(audio, 0, 12_000));
        assertEquals(480, DuplexPlayback.excessSilence(audio, 0, 12_480));
        assertEquals(1920, DuplexPlayback.excessSilence(audio, 0, 144_000));
        audio[481] = -1;
        assertEquals(480, DuplexPlayback.excessSilence(audio, 0, 144_000));
        assertEquals(0, DuplexPlayback.excessSilence(audio, 480, 144_000));
        assertEquals(960, DuplexPlayback.excessSilence(audio, 960, 144_000));
        audio[0] = 33;
        assertEquals(0, DuplexPlayback.excessSilence(audio, 0, 144_000));
    }
}
