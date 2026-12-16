package pl.proactivelive.app;

import android.os.Handler;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.IOException;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

import okhttp3.Call;
import okhttp3.Callback;
import okhttp3.MediaType;
import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.RequestBody;
import okhttp3.Response;

final class ContentReportClient {
    enum Reason {
        HARMFUL("harmful"), HATEFUL("hateful"), SEXUAL("sexual"),
        VIOLENT("violent"), DECEPTIVE("deceptive"), OTHER("other");

        final String value;

        Reason(String value) {
            this.value = value;
        }
    }

    record Result(boolean accepted) {}

    private static final MediaType JSON = MediaType.get("application/json; charset=utf-8");
    private static final int MAX_RESPONSE_LENGTH = 32_000;
    private static final int MAX_COMMENT_LENGTH = 2_000;

    private final Handler main;
    private final OkHttpClient client = new OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .readTimeout(20, TimeUnit.SECONDS)
            .writeTimeout(20, TimeUnit.SECONDS)
            .callTimeout(30, TimeUnit.SECONDS)
            .build();

    ContentReportClient(Handler main) {
        this.main = main;
    }

    boolean available() {
        return BuildConfig.CONTENT_REPORT_ENDPOINT.startsWith("https://");
    }

    void send(String responseText, Reason reason, String comment, Consumer<Result> complete) {
        if (!available() || responseText == null || responseText.isBlank() || reason == null) {
            main.post(() -> complete.accept(new Result(false)));
            return;
        }
        try {
            JSONObject body = new JSONObject()
                    .put("reportId", UUID.randomUUID().toString())
                    .put("response", limit(responseText.trim(), MAX_RESPONSE_LENGTH))
                    .put("reason", reason.value)
                    .put("comment", limit(comment == null ? "" : comment.trim(), MAX_COMMENT_LENGTH))
                    .put("appVersion", BuildConfig.VERSION_NAME)
                    .put("language", Locale.getDefault().toLanguageTag());
            Request request = new Request.Builder()
                    .url(BuildConfig.CONTENT_REPORT_ENDPOINT)
                    .header("Accept", "application/json")
                    .post(RequestBody.create(body.toString(), JSON))
                    .build();
            client.newCall(request).enqueue(new Callback() {
                @Override
                public void onFailure(Call call, IOException error) {
                    finish(complete, false);
                }

                @Override
                public void onResponse(Call call, Response response) {
                    try (response) {
                        finish(complete, response.isSuccessful());
                    }
                }
            });
        } catch (JSONException | IllegalArgumentException error) {
            finish(complete, false);
        }
    }

    private void finish(Consumer<Result> complete, boolean accepted) {
        main.post(() -> complete.accept(new Result(accepted)));
    }

    private static String limit(String value, int maximum) {
        return value.length() <= maximum ? value : value.substring(0, maximum);
    }
}
