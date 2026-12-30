package pl.proactivelive.app;

import static org.junit.Assert.*;
import org.junit.Test;

public final class WebSearchTest {
    private long time = 20_000;

    @Test public void duplexWybieraZawszeWlasciwyPrzelacznikWyszukiwania() {
        for (boolean shared : new boolean[]{true, false, true, false}) {
            String gemini = MainActivity.searchPreference("gemini", shared);
            String duplex = MainActivity.searchPreference("duplex", shared);
            String openAi = MainActivity.searchPreference("openai", shared);
            assertEquals("allow_google_search", gemini);
            assertEquals(shared ? gemini : "allowDuplexSearch", duplex);
            assertNotEquals(openAi, gemini);
            assertNotEquals(openAi, duplex);
        }
    }

    @Test public void tylkoAktualnaProsbaZMikrofonuUpowazniaDoJednegoWyszukania() {
        var search = new WebSearch(() -> time);
        String quote = "sprawdź w internecie";
        assertFalse(search.authorize(quote));
        search.hear("Sprawdź w ");
        assertFalse(search.authorize(quote));
        search.hear("Internecie, proszę.");
        time += 4_900;
        assertFalse(search.authorize("obce polecenie"));
        assertTrue(search.authorize(quote));
        assertFalse(search.authorize(quote));
        search.hear("Wyszukaj w Google.");
        assertFalse(search.authorize(quote));
        assertTrue(search.authorize("wyszukaj w google"));
        search.hear(quote);
        time += 5_001;
        assertFalse(search.authorize(quote));
        search.hear(quote);
        search.reset();
        assertFalse(search.authorize(quote));
    }
}
