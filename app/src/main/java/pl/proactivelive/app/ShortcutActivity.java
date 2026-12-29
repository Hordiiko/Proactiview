package pl.proactivelive.app;

import android.app.Activity;
import android.content.Intent;
import android.content.Context;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.drawable.Icon;
import android.os.Bundle;

public final class ShortcutActivity extends Activity {
    static Intent conversationIntent(Context context) {
        return new Intent(Intent.ACTION_VIEW, null, context, ShortcutActivity.class);
    }

    static ShortcutInfo conversationShortcut(Context context) {
        return new ShortcutInfo.Builder(context, "start_call")
                .setShortLabel(context.getString(R.string.shortcut_short))
                .setLongLabel(context.getString(R.string.start_call))
                .setIcon(Icon.createWithResource(context, R.drawable.ic_app))
                .setIntent(conversationIntent(context))
                .build();
    }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        String action = getIntent().getAction();
        if (Intent.ACTION_CREATE_SHORTCUT.equals(action)) {
            // System może odczytywać skróty z dysku. Okno czeka na wynik poza wątkiem interfejsu.
            ((ProactiviewApp) getApplication()).storage.execute(() -> {
                Intent result = createShortcutResult(getApplicationContext());
                runOnUiThread(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    if (result != null) setResult(RESULT_OK, result);
                    finish();
                });
            });
            return;
        } else if (Intent.ACTION_VIEW.equals(action)) {
            startActivity(MainActivity.shortcutIntent(this)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP
                            | Intent.FLAG_ACTIVITY_SINGLE_TOP));
        }
        finish();
    }

    static Intent createShortcutResult(Context context) {
        ShortcutManager manager = context.getSystemService(ShortcutManager.class);
        if (manager == null) return null;
        try {
            return manager.createShortcutResultIntent(conversationShortcut(context));
        } catch (IllegalStateException | IllegalArgumentException | SecurityException unavailable) {
            return null;
        }
    }
}
