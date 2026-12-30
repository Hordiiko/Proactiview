package pl.proactivelive.app;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.provider.OpenableColumns;

import java.io.FileNotFoundException;
import java.io.IOException;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

/** Jedna tymczasowa migawka w pamięci. Przyznany URI nigdy nie odsłania nowych wpisów. */
public final class ReportProvider extends ContentProvider {
    private static final String NAME = "Proactiview-Android.txt";
    private static final int VALID_MS = 15 * 60 * 1000;
    private record Report(Uri uri, byte[] bytes, long expires) {}
    private static final AtomicReference<Report> current = new AtomicReference<>();

    static Uri prepare(byte[] data) {
        Uri uri = new Uri.Builder().scheme("content").authority(BuildConfig.APPLICATION_ID + ".diagnostics")
                .appendPath(UUID.randomUUID().toString()).appendPath(NAME).build();
        current.set(new Report(uri, data, SystemClock.elapsedRealtime() + VALID_MS));
        new Handler(Looper.getMainLooper()).postDelayed(() -> discard(uri), VALID_MS);
        return uri;
    }

    static void discard(Uri uri) {
        Report report = current.get();
        if (report != null && report.uri().equals(uri)) current.compareAndSet(report, null);
    }

    private static Report find(Uri uri) {
        Report report = current.get();
        return report != null && report.uri().equals(uri) && SystemClock.elapsedRealtime() < report.expires()
                ? report : null;
    }

    @Override public boolean onCreate() { return true; }
    @Override public String getType(Uri uri) { return find(uri) != null ? "text/plain" : null; }

    @Override
    public Cursor query(Uri uri, String[] projection, String selection, String[] args, String order) {
        Report report = find(uri);
        if (report == null) return null;
        if (projection == null) projection = new String[]{OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE};
        MatrixCursor cursor = new MatrixCursor(projection, 1);
        MatrixCursor.RowBuilder row = cursor.newRow();
        for (String column : projection) {
            if (OpenableColumns.DISPLAY_NAME.equals(column)) row.add(NAME);
            else if (OpenableColumns.SIZE.equals(column)) row.add(report.bytes().length);
            else row.add(null);
        }
        return cursor;
    }

    @Override
    public ParcelFileDescriptor openFile(Uri uri, String mode) throws FileNotFoundException {
        Report report = find(uri);
        if (!"r".equals(mode) || report == null) throw new FileNotFoundException();
        return openPipeHelper(uri, "text/plain", null, report.bytes(), (pipe, dest, type, options, bytes) -> {
            try (var stream = new ParcelFileDescriptor.AutoCloseOutputStream(pipe)) {
                stream.write(bytes);
            } catch (IOException ignored) {
                // Klient pocztowy może przerwać odczyt po anulowaniu tworzenia wiadomości.
            }
        });
    }

    @Override public Uri insert(Uri uri, ContentValues values) { throw new UnsupportedOperationException(); }
    @Override public int update(Uri uri, ContentValues values, String where, String[] args) { throw new UnsupportedOperationException(); }
    @Override public int delete(Uri uri, String where, String[] args) { throw new UnsupportedOperationException(); }
}
