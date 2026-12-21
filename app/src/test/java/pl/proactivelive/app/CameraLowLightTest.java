package pl.proactivelive.app;

import static org.junit.Assert.assertEquals;
import static pl.proactivelive.app.CameraLowLight.Decision.ENABLE;
import static pl.proactivelive.app.CameraLowLight.Decision.HOLD;
import static pl.proactivelive.app.CameraLowLight.Decision.SEND;

import org.junit.Test;

public final class CameraLowLightTest {
    @Test
    public void detectsDarknessLongAfterTheFirstBrightFrame() {
        CameraLowLight lighting = new CameraLowLight();
        assertEquals(SEND, lighting.observe(false, 0));
        assertEquals(HOLD, lighting.observe(true, 60_000));
        assertEquals(ENABLE, lighting.observe(true, 61_000));
        assertEquals(SEND, lighting.observe(true, 62_000));
    }

    @Test
    public void waitsForExposureAndCanStartAgainAfterBrightnessReturns() {
        CameraLowLight lighting = new CameraLowLight();
        assertEquals(HOLD, lighting.observe(true, 0));
        assertEquals(HOLD, lighting.observe(true, 1_000));
        assertEquals(ENABLE, lighting.observe(true, 2_000));
        assertEquals(SEND, lighting.observe(false, 3_000));
        assertEquals(HOLD, lighting.observe(true, 4_000));
        assertEquals(SEND, lighting.observe(false, 5_000));
        assertEquals(HOLD, lighting.observe(true, 6_000));
        assertEquals(ENABLE, lighting.observe(true, 7_000));
    }
}
