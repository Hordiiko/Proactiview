package pl.proactivelive.app;

/** Runs on the call's main thread. A pause drains only the reply already in progress. */
final class ResponsePause {
    private static final long QUIET_MS = 550;
    private static final int PCM_BYTES_PER_MS = 48; // 24 kHz, mono, signed 16-bit
    private long lastSpeechEnd;
    private long audioEnd;
    private boolean speaking;
    private boolean paused;
    private boolean draining;

    void pause(long now) {
        paused = true;
        draining = speaking && now < lastSpeechEnd + QUIET_MS;
    }

    void resume() {
        paused = false;
        endReply();
    }

    void endReply() {
        speaking = false;
        draining = false;
        lastSpeechEnd = 0;
        audioEnd = 0;
    }

    boolean acceptsReply() {
        return !paused || draining;
    }

    boolean accept(byte[] pcm, long now) {
        if (paused && (!draining || now >= lastSpeechEnd + QUIET_MS)) {
            endReply();
            return false;
        }
        // Duplex streams silence between replies. Count both gaps and silent PCM.
        int lastVoice = -1;
        for (int i = pcm.length - 2; i >= 0; i -= 2) {
            int sample = (pcm[i] & 255) | (pcm[i + 1] << 8);
            if (Math.abs(sample) > 160) {
                lastVoice = i;
                break;
            }
        }
        long start = Math.max(now, audioEnd);
        audioEnd = start + pcm.length / PCM_BYTES_PER_MS;
        if (lastVoice >= 0) {
            speaking = true;
            lastSpeechEnd = start + (lastVoice + 2) / PCM_BYTES_PER_MS;
        } else if (audioEnd >= lastSpeechEnd + QUIET_MS) {
            endReply();
        }
        return !paused || draining;
    }
}
