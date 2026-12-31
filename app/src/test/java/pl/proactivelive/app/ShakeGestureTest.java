package pl.proactivelive.app;

import static org.junit.Assert.*;
import static pl.proactivelive.app.ShakeGesture.Sensitivity.*;

import org.junit.Test;

public final class ShakeGestureTest {
    private static boolean sample(ShakeGesture.Pattern pattern, float x, long millis) {
        return pattern.detect(new float[]{x, 0, 0}, false, millis * 1_000_000L);
    }

    private static boolean shake(ShakeGesture.Sensitivity level, float strength) {
        var pattern = new ShakeGesture.Pattern(level);
        assertFalse(sample(pattern, strength, 0));
        boolean first = sample(pattern, -strength, 120);
        boolean second = sample(pattern, strength, 240);
        return first || second;
    }

    @Test public void wszystkiePoziomyOdrzucajaSlabszePotrzasniecia() {
        assertFalse(shake(HIGH, 5));
        assertFalse(shake(STANDARD, 7));
        assertFalse(shake(LOW, 13));
        assertTrue(shake(HIGH, 7));
        assertTrue(shake(STANDARD, 10));
        assertFalse(shake(LOW, 10));
        assertTrue(shake(LOW, 17));
        assertEquals(LOW, ShakeGesture.Sensitivity.fromPreference(0));
        assertEquals(STANDARD, ShakeGesture.Sensitivity.fromPreference(1));
        assertEquals(HIGH, ShakeGesture.Sensitivity.fromPreference(2));
        assertEquals(STANDARD, ShakeGesture.Sensitivity.fromPreference(-1));
    }

    @Test public void pojedynczyWstrzasIKrokiNieWystarcza() {
        for (var level : ShakeGesture.Sensitivity.values()) {
            var pattern = new ShakeGesture.Pattern(level);
            assertFalse(sample(pattern, 24, 0));
            assertFalse(sample(pattern, 0, 100));
            assertFalse(sample(pattern, 24, 180));
            assertFalse(sample(pattern, -24, 600));
            assertFalse(sample(pattern, 24, 635));
            assertFalse(pattern.detect(new float[]{0, 25, 0}, false, 750_000_000L));
            assertFalse(sample(pattern, 24, 1_150));
        }
    }

    @Test public void niskiPoziomWymagaDwochZmianKierunku() {
        var pattern = new ShakeGesture.Pattern(LOW);
        assertFalse(sample(pattern, 20, 0));
        assertFalse(sample(pattern, -20, 120));
        assertTrue(sample(pattern, 20, 240));
    }

    @Test public void ciaglyRuchToJedenGestANastepnyPoUspokojeniu() {
        for (var level : ShakeGesture.Sensitivity.values()) {
            var pattern = new ShakeGesture.Pattern(level);
            int count = 0;
            for (int step = 0; step < 20; step++) {
                if (sample(pattern, step % 2 == 0 ? 20 : -20, step * 120L)) count++;
            }
            assertEquals(1, count);
            assertFalse(sample(pattern, 0, 2_800));
            for (int step = 0; step < 3; step++) {
                if (sample(pattern, step % 2 == 0 ? 20 : -20, 3_000 + step * 120L)) count++;
            }
            assertEquals(2, count);
        }
    }

    @Test public void zapasowyAkcelerometrRozpoznajeRuchBezGrawitacji() {
        for (var level : ShakeGesture.Sensitivity.values()) {
            var pattern = new ShakeGesture.Pattern(level);
            int count = 0;
            for (int i = 0; i < 10; i++) {
                assertFalse(pattern.detect(new float[]{0, 0, 9.81f}, true, i * 20_000_000L));
            }
            for (int i = 0; i < 3; i++) {
                if (pattern.detect(new float[]{0, i == 1 ? -23 : 23, 9.81f}, true,
                        240_000_000L + i * 120_000_000L)) count++;
            }
            assertEquals(1, count);
        }
    }
}
