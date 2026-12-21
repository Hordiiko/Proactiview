package pl.proactivelive.app;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

public final class GeminiLiveErrorTest {
    @Test
    public void rozpoznajeWyczerpaneKredytyPrzedplacone() {
        assertEquals(R.string.call_quota_error, GeminiLive.serviceStatus(1011,
                "Your prepayment credits are depleted. Please go to AI Studio."));
    }

    @Test
    public void odrozniaOdrzuconyKluczOdBrakuSrodkow() {
        assertEquals(R.string.call_api_error, GeminiLive.serviceStatus(1008, "Invalid API key"));
    }
}
