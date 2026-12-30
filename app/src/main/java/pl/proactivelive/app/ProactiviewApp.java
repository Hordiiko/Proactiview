package pl.proactivelive.app;

import android.app.Application;

import java.io.File;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class ProactiviewApp extends Application {
    final ExecutorService storage = Executors.newSingleThreadExecutor();
    final ExecutorService captures = Executors.newSingleThreadExecutor();
    HistoryStore history;
    private DiagnosticLog diagnostics;

    @Override
    public void onCreate() {
        super.onCreate();
        diagnostics = new DiagnosticLog(new File(getNoBackupFilesDir(), "diagnostics.txt"));
        record(DiagnosticLog.Event.APP_START);
        history = new HistoryStore(this);
    }

    void record(DiagnosticLog.Event event) {
        record(event, 0);
    }

    void record(DiagnosticLog.Event event, long elapsedMs) {
        long now = System.currentTimeMillis();
        storage.execute(() -> diagnostics.record(now, event, elapsedMs));
    }

    byte[] diagnosticReport(DiagnosticLog.Settings settings) throws IOException {
        return diagnostics.report(System.currentTimeMillis(), settings);
    }
}
