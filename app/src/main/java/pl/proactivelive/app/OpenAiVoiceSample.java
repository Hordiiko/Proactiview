package pl.proactivelive.app;

import static pl.proactivelive.app.OpenAiLive.object;

import android.os.Handler;
import android.util.Base64;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.function.Consumer;

import okhttp3.Request;
import okhttp3.Response;
import okhttp3.WebSocket;
import okhttp3.WebSocketListener;

final class OpenAiVoiceSample extends WebSocketListener {
    private final Handler main;
    private final ByteArrayOutputStream audio = new ByteArrayOutputStream();
    private final String voice;
    private final String text;
    private final Consumer<byte[]> finished;
    private final Runnable idle = () -> complete(true);
    private WebSocket socket;
    private boolean closed;
    private final Runnable silence = new Runnable() {
        private final String frame = Base64.encodeToString(new byte[2400], Base64.NO_WRAP);
        @Override public void run() {
            if (closed) return;
            socket.send(object("type", "session.input_audio.append", "audio", frame).toString());
            main.postDelayed(this, 50);
        }
    };

    OpenAiVoiceSample(Handler main, String key, String voice, String text, Consumer<byte[]> finished) {
        this.main = main;
        this.voice = voice;
        this.text = text;
        this.finished = finished;
        socket = OpenAiLive.HTTP.newWebSocket(new Request.Builder().url("wss://api.openai.com/v1/live/sessions")
                .header("Authorization", "Bearer " + key).build(), this);
    }

    @Override public void onOpen(WebSocket ws, Response response) {
        ws.send(object("type", "session.start", "session", object("model", OpenAiLive.MODEL, "store", false,
                "audio", object("format", object("type", "audio/pcm", "rate", 24000),
                        "output", object("voice", voice)),
                "instructions", "Read the sample sentence aloud once and stop speaking.",
                "delegation", object("type", "client"))).toString());
    }

    @Override public void onMessage(WebSocket ws, String value) {
        main.post(() -> {
            if (closed) return;
            try {
                JSONObject message = new JSONObject(value);
                switch (message.getString("type")) {
                    case "session.started" -> {
                        ws.send(object("type", "session.instructions.append", "event_id", UUID.randomUUID().toString(),
                                "delegation_id", JSONObject.NULL, "content", "Say this aloud now, exactly once: " + text).toString());
                        silence.run();
                    }
                    case "session.output_audio.delta" -> {
                        byte[] bytes = Base64.decode(message.getString("delta"), Base64.DEFAULT);
                        int count = Math.min(bytes.length, 384_000 - audio.size());
                        if (audio.size() == 0 && !audible(bytes)) return;
                        audio.write(bytes, 0, count - count % 2);
                        main.removeCallbacks(idle);
                        if (audio.size() >= 384_000) complete(true);
                        else main.postDelayed(idle, 1500);
                    }
                    case "session.closed", "error" -> complete(audio.size() != 0);
                }
            } catch (JSONException | IllegalArgumentException error) { complete(false); }
        });
    }

    @Override public void onFailure(WebSocket socket, Throwable error, Response response) {
        main.post(() -> complete(false));
    }

    private void complete(boolean success) {
        if (closed) return;
        closed = true;
        main.removeCallbacks(idle);
        main.removeCallbacks(silence);
        socket.send(object("type", "session.close").toString());
        socket.close(1000, null);
        finished.accept(success ? wave(audio.toByteArray()) : null);
    }

    void cancel() {
        closed = true;
        main.removeCallbacks(idle);
        main.removeCallbacks(silence);
        socket.cancel();
    }

    private static boolean audible(byte[] data) {
        ByteBuffer pcm = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN);
        while (pcm.remaining() >= 2) if (Math.abs((int) pcm.getShort()) > 25) return true;
        return false;
    }

    private static byte[] wave(byte[] pcm) {
        ByteBuffer wave = ByteBuffer.allocate(44 + pcm.length).order(ByteOrder.LITTLE_ENDIAN);
        wave.put("RIFF".getBytes(StandardCharsets.US_ASCII)).putInt(36 + pcm.length)
                .put("WAVEfmt ".getBytes(StandardCharsets.US_ASCII)).putInt(16)
                .putShort((short) 1).putShort((short) 1).putInt(24_000).putInt(48_000)
                .putShort((short) 2).putShort((short) 16).put("data".getBytes(StandardCharsets.US_ASCII))
                .putInt(pcm.length).put(pcm);
        return wave.array();
    }
}
