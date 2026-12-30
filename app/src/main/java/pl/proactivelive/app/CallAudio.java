package pl.proactivelive.app;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioTrack;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Process;
import android.os.SystemClock;

import java.util.ArrayDeque;

final class CallAudio {
    interface AudioInput {
        boolean onAudio(byte[] data, int length);
    }

    static final class Microphone {
        private static final int RATE = 16000;

        private final AudioInput input;
        private final Context context;
        private final Runnable started;
        private final Runnable streaming;
        private final Runnable failed;
        private final Object lock = new Object();
        private volatile boolean closed;
        private AudioRecord activeRecord;

        Microphone(Context context, AudioInput input, Runnable started, Runnable streaming, Runnable failed) {
            this.context = context;
            this.input = input;
            this.started = started;
            this.streaming = streaming;
            this.failed = failed;
        }

        void start() {
            new Thread(this::record, "Gemini microphone").start();
        }

        private void record() {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO);
            AudioRecord recorder = null;
            AcousticEchoCanceler echoCanceler = null;
            try {
                if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED) {
                    throw new SecurityException("Microphone permission was revoked");
                }
                int minimum = AudioRecord.getMinBufferSize(RATE,
                        AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                if (minimum <= 0) throw new IllegalStateException("PCM recording unavailable");
                recorder = new AudioRecord(MediaRecorder.AudioSource.VOICE_COMMUNICATION, RATE,
                        AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
                        Math.max(minimum * 2, 3200));
                if (recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                    throw new IllegalStateException("Could not initialize microphone");
                }
                if (AcousticEchoCanceler.isAvailable()) {
                    echoCanceler = AcousticEchoCanceler.create(recorder.getAudioSessionId());
                    if (echoCanceler != null) echoCanceler.setEnabled(true);
                }
                ((ProactiviewApp) context.getApplicationContext()).record(echoState(echoCanceler));
                synchronized (lock) {
                    if (closed) return;
                    recorder.startRecording();
                    if (recorder.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                        throw new IllegalStateException("Could not start microphone");
                    }
                    activeRecord = recorder;
                }
                started.run();
                byte[] chunk = new byte[1280]; // 40 ms of 16-bit mono audio.
                boolean firstPacketSent = false;
                while (!closed) {
                    int count = recorder.read(chunk, 0, chunk.length, AudioRecord.READ_BLOCKING);
                    if (count < 0) throw new IllegalStateException("Microphone read failed");
                    if (count == 0 || closed) continue;
                    boolean sent = input.onAudio(chunk, count);
                    if (sent && !firstPacketSent) {
                        firstPacketSent = true;
                        streaming.run();
                    }
                }
            } catch (RuntimeException error) {
                if (!closed) failed.run();
            } finally {
                synchronized (lock) {
                    activeRecord = null;
                    if (echoCanceler != null) echoCanceler.release();
                    if (recorder != null) recorder.release();
                }
            }
        }

        private static DiagnosticLog.Event echoState(AcousticEchoCanceler effect) {
            if (effect == null) return DiagnosticLog.Event.SYSTEM_AEC_UNAVAILABLE;
            try {
                return effect.getEnabled() ? DiagnosticLog.Event.SYSTEM_AEC_ON : DiagnosticLog.Event.SYSTEM_AEC_OFF;
            } catch (RuntimeException ignored) {
                return DiagnosticLog.Event.SYSTEM_AEC_UNKNOWN;
            }
        }

        void close() {
            closed = true;
            synchronized (lock) {
                if (activeRecord != null
                        && activeRecord.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) {
                    activeRecord.stop();
                }
            }
        }
    }

    static final class Speaker {
        private final ProactiviewApp app;
        private boolean duplex;
        private long peakBytes;
        private long lastReport;
        private volatile long speechUntil;
        private static final int RATE = 24000;
        private static final int ECHO_TAIL_MS = 220;
        private static final int MAX_PENDING_BYTES = RATE * 2 * 45;

        private final HandlerThread thread = new HandlerThread("Gemini playback",
                Process.THREAD_PRIORITY_AUDIO);
        private final Handler worker;
        private final ArrayDeque<byte[]> pending = new ArrayDeque<>();
        private final Runnable started;
        private final Runnable failed;
        private final Runnable drain = this::drain;
        private volatile boolean closed;
        private boolean paused;
        private volatile long echoUntil;
        private AudioTrack track;
        private long framesWritten;
        private int pendingBytes;
        private int offset;

        Speaker(ProactiviewApp app, Runnable started, Runnable failed) {
            this.app = app;
            this.started = started;
            this.failed = failed;
            thread.start();
            worker = new Handler(thread.getLooper());
            worker.post(this::open);
        }

        private void open() {
            if (closed) return;
            try {
                int minimum = AudioTrack.getMinBufferSize(RATE,
                        AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT);
                if (minimum <= 0) throw new IllegalStateException("PCM playback unavailable");
                track = new AudioTrack.Builder()
                        .setAudioAttributes(new AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build())
                        .setAudioFormat(new AudioFormat.Builder()
                                .setSampleRate(RATE)
                                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                                .build())
                        .setBufferSizeInBytes(Math.max(minimum, 4800))
                        .setTransferMode(AudioTrack.MODE_STREAM)
                        .build();
                if (track.getState() != AudioTrack.STATE_INITIALIZED) {
                    throw new IllegalStateException("Could not initialize playback");
                }
                if (!paused) track.play();
                started.run();
            } catch (RuntimeException error) {
                failed.run();
                close();
            }
        }

        void play(byte[] data, boolean duplexMode) {
            if (closed || data.length == 0) return;
            worker.post(() -> {
                if (closed || track == null) return;
                if (pendingBytes + data.length > MAX_PENDING_BYTES) {
                    failed.run();
                    close();
                    return;
                }
                boolean wasEmpty = pending.isEmpty();
                duplex = duplexMode;
                pending.add(data);
                pendingBytes += data.length;
                if (duplex) {
                    peakBytes = Math.max(peakBytes, queueBytes());
                    long now = SystemClock.elapsedRealtime();
                    if (lastReport == 0) lastReport = now;
                    if (now - lastReport >= 30_000) reportPeak();
                }
                if (wasEmpty && !paused) drain();
            });
        }

        private long queueBytes() {
            return DuplexPlayback.queuedBytes(pendingBytes, framesWritten,
                    Integer.toUnsignedLong(track.getPlaybackHeadPosition()), track.getBufferSizeInFrames());
        }

        private void reportPeak() {
            if (peakBytes > 0) app.record(DiagnosticLog.Event.DUPLEX_PLAYBACK_PEAK_MS,
                    peakBytes / DuplexPlayback.BYTES_PER_MS);
            peakBytes = 0;
            lastReport = 0;
        }

        boolean playingSpeech() { return SystemClock.elapsedRealtime() < speechUntil; }

        private void drain() {
            while (!closed && !paused && !pending.isEmpty()) {
                byte[] data = pending.element();
                if (duplex && pendingBytes > 0) {
                    int skip = DuplexPlayback.excessSilence(data, offset, queueBytes());
                    pendingBytes -= skip;
                    offset += skip;
                    if (offset == data.length) {
                        pending.remove();
                        offset = 0;
                        continue;
                    }
                }
                // Publish a hold before writing so capture cannot race the first audible frame.
                echoUntil = Math.max(echoUntil, SystemClock.elapsedRealtime() + ECHO_TAIL_MS);
                int count;
                try {
                    count = track.write(data, offset, data.length - offset, AudioTrack.WRITE_NON_BLOCKING);
                } catch (RuntimeException error) {
                    count = AudioTrack.ERROR;
                }
                if (count < 0) {
                    failed.run();
                    close();
                    return;
                }
                if (count > 0) {
                    framesWritten += count / 2;
                    long framesPending = framesWritten - Integer.toUnsignedLong(track.getPlaybackHeadPosition());
                    long remaining = Math.min(track.getBufferSizeInFrames(), Math.max(0, framesPending));
                    if (duplex && DuplexPlayback.audible(data, offset, count)) {
                        speechUntil = SystemClock.elapsedRealtime() + remaining * 1000 / RATE;
                    }
                    echoUntil = SystemClock.elapsedRealtime() + ECHO_TAIL_MS + remaining * 1000 / RATE;
                }
                offset += count;
                pendingBytes -= count;
                if (offset == data.length) {
                    pending.remove();
                    offset = 0;
                } else {
                    worker.postDelayed(drain, 10);
                    return;
                }
            }
        }

        boolean mayEcho() {
            return SystemClock.elapsedRealtime() < echoUntil;
        }

        void setDucked(boolean ducked) {
            worker.post(() -> {
                if (!closed && track != null) track.setVolume(ducked ? 0.5f : 1f);
            });
        }

        void pause() {
            worker.post(() -> {
                if (closed || paused) return;
                paused = true;
                worker.removeCallbacks(drain);
                if (track != null) track.pause();
            });
        }

        void resume() {
            worker.post(() -> {
                if (closed || !paused) return;
                paused = false;
                if (track != null) track.play();
                if (!pending.isEmpty()) drain();
            });
        }

        void interrupt() {
            worker.post(() -> {
                clearQueue();
                if (closed || track == null) return;
                track.pause();
                track.flush();
                framesWritten = 0;
                if (mayEcho()) echoUntil = SystemClock.elapsedRealtime() + ECHO_TAIL_MS;
                if (!paused) track.play();
            });
        }

        void close() {
            if (closed) return;
            closed = true;
            worker.postAtFrontOfQueue(() -> {
                clearQueue();
                if (track != null) {
                    track.release();
                    track = null;
                }
                thread.quit();
            });
        }

        private void clearQueue() {
            reportPeak();
            speechUntil = 0;
            worker.removeCallbacks(drain);
            pending.clear();
            pendingBytes = 0;
            offset = 0;
        }
    }
}
