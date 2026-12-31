package pl.proactivelive.app;

import android.content.Context;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;

final class ShakeGesture implements SensorEventListener {
    enum Sensitivity {
        // Przyspieszenie liniowe bez grawitacji, w m/s².
        LOW(16.5, 2), STANDARD(9.5, 1), HIGH(6.5, 1);

        final double threshold;
        final int reversals;

        Sensitivity(double threshold, int reversals) {
            this.threshold = threshold;
            this.reversals = reversals;
        }

        static Sensitivity fromPreference(int index) {
            Sensitivity[] choices = values();
            return index >= 0 && index < choices.length ? choices[index] : STANDARD;
        }
    }

    private static final long MIN_GAP_NS = 60_000_000L;
    private static final long MAX_GAP_NS = 450_000_000L;
    private static final long QUIET_GAP_NS = 400_000_000L;
    private static final double OPPOSING_DOT = -0.4;

    private final SensorManager sensors;
    private final Runnable detected;
    private Pattern pattern;
    private boolean listening;

    ShakeGesture(Context context, Runnable detected) {
        sensors = context.getSystemService(SensorManager.class);
        this.detected = detected;
    }

    boolean start(Sensitivity sensitivity) {
        if (sensors == null || listening) return listening;
        pattern = new Pattern(sensitivity);
        Sensor linear = sensors.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION);
        if (linear != null) listening = sensors.registerListener(this, linear, SensorManager.SENSOR_DELAY_GAME);
        if (!listening) {
            Sensor raw = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
            if (raw != null) listening = sensors.registerListener(this, raw, SensorManager.SENSOR_DELAY_GAME);
        }
        return listening;
    }

    void stop() {
        if (listening) sensors.unregisterListener(this);
        listening = false;
        pattern = null;
    }

    @Override
    public void onSensorChanged(SensorEvent event) {
        if (!listening) return;
        boolean raw = event.sensor.getType() == Sensor.TYPE_ACCELEROMETER;
        if (pattern.detect(event.values, raw, event.timestamp)) detected.run();
    }

    static final class Pattern {
        private final float[] gravity = new float[3];
        private final float[] motion = new float[3];
        private final float[] reference = new float[3];
        private final Sensitivity sensitivity;
        private boolean gravityKnown;
        private long firstPeak = -1;
        private double referenceMagnitude;
        private int reversals;
        private long settlingSince = -1;

        Pattern(Sensitivity sensitivity) {
            this.sensitivity = sensitivity;
        }

        boolean detect(float[] values, boolean raw, long timestamp) {
            double squared = 0;
            for (int axis = 0; axis < gravity.length; axis++) {
                float acceleration = values[axis];
                if (raw) {
                    gravity[axis] = gravityKnown ? 0.9f * gravity[axis] + 0.1f * acceleration : acceleration;
                    acceleration -= gravity[axis];
                }
                motion[axis] = acceleration;
                squared += acceleration * acceleration;
            }
            gravityKnown = true;
            return isShake(Math.sqrt(squared), timestamp);
        }

        private boolean isShake(double acceleration, long timestamp) {
            double threshold = sensitivity.threshold;
            if (settlingSince >= 0) {
                if (acceleration > threshold * 0.6) settlingSince = timestamp;
                else if (timestamp - settlingSince >= QUIET_GAP_NS) settlingSince = -1;
                return false;
            }
            if (acceleration < threshold) return false;

            long gap = timestamp - firstPeak;
            if (firstPeak < 0 || gap > MAX_GAP_NS) {
                reversals = 0;
                rememberPeak(acceleration, timestamp);
                return false;
            }
            double dot = 0;
            for (int axis = 0; axis < motion.length; axis++) dot += motion[axis] * reference[axis];
            // A reversal distinguishes a deliberate shake from a single bump or sustained movement.
            if (gap >= MIN_GAP_NS && dot <= OPPOSING_DOT * acceleration * referenceMagnitude) {
                if (++reversals < sensitivity.reversals) {
                    rememberPeak(acceleration, timestamp);
                    return false;
                }
                firstPeak = -1;
                settlingSince = timestamp;
                return true;
            }
            return false;
        }

        private void rememberPeak(double acceleration, long timestamp) {
            System.arraycopy(motion, 0, reference, 0, motion.length);
            firstPeak = timestamp;
            referenceMagnitude = acceleration;
        }
    }

    @Override
    public void onAccuracyChanged(Sensor sensor, int accuracy) {}
}
