package pl.proactivelive.app;

final class CameraLowLight {
    enum Decision { SEND, HOLD, ENABLE }

    private static final long EXPOSURE_SETTLE_MS = 1_000;
    private static final int GRID = 12;
    private static final int DARK_LUMA = 35;
    private long firstFrameAt = -1;
    private int darkFrames;
    private boolean attempted;

    Decision observe(boolean dark, long capturedAt) {
        if (firstFrameAt < 0) firstFrameAt = capturedAt;
        if (!dark) {
            darkFrames = 0;
            attempted = false;
            return Decision.SEND;
        }
        if (attempted) return Decision.SEND;
        if (capturedAt - firstFrameAt < EXPOSURE_SETTLE_MS || ++darkFrames < 2) return Decision.HOLD;
        attempted = true;
        return Decision.ENABLE;
    }

    static boolean isVeryDark(byte[] luminance, int width, int height) {
        int dark = 0;
        for (int row = 0; row < GRID; row++) {
            int rowOffset = ((2 * row + 1) * height / (2 * GRID)) * width;
            for (int column = 0; column < GRID; column++) {
                int x = (2 * column + 1) * width / (2 * GRID);
                if ((luminance[rowOffset + x] & 0xff) <= DARK_LUMA) dark++;
            }
        }
        return dark * 100 >= 94 * GRID * GRID;
    }
}
