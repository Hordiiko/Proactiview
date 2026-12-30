package pl.proactivelive.app;

/** Bufor wyjściowy Duplex, PCM 24 kHz, próbki 16-bitowe mono. */
final class DuplexPlayback {
    static final int TARGET_MS = 250;
    static final int BYTES_PER_MS = 48;
    private static final int BLOCK = 10 * BYTES_PER_MS;

    static long queuedBytes(int waiting, long writtenFrames, long playedFrames, int capacityFrames) {
        return waiting + 2L * Math.min(capacityFrames, Math.max(0, writtenFrames - playedFrames));
    }

    // Po spiętrzeniu pakietów pomijamy tylko całe, ciche bloki. Nie usuwamy słów
    // z odpowiedzi i nie podejmujemy decyzji o przerwaniu na podstawie mikrofonu.
    static int excessSilence(byte[] data, int offset, long queueBytes) {
        long excess = queueBytes - (long) TARGET_MS * BYTES_PER_MS;
        int skip = 0;
        while (skip + BLOCK <= excess && offset + skip + BLOCK <= data.length) {
            if (audible(data, offset + skip, BLOCK)) break;
            skip += BLOCK;
        }
        return skip;
    }

    static boolean audible(byte[] data, int offset, int count) {
        for (int i = offset; i + 1 < offset + count; i += 2) {
            int sample = (data[i] & 255) | (data[i + 1] << 8);
            if (Math.abs(sample) > 32) return true;
        }
        return false;
    }
}
