package pl.proactivelive.app;

import android.content.SharedPreferences;

enum CallShortcut {
    MODEL("model", R.string.switch_model),
    FLASHLIGHT("flashlight", R.string.flashlight_toggle),
    MICROPHONE("microphone", R.string.call_toggle_microphone),
    CAMERA("camera", R.string.call_toggle_camera),
    END("end", R.string.call_end),
    CAPTURE("capture", R.string.call_capture_view),
    MESSAGE("message", R.string.call_send_shortcut_message);

    final String id;
    final int label;

    CallShortcut(String id, int label) {
        this.id = id;
        this.label = label;
    }

    static CallShortcut preference(SharedPreferences preferences, boolean volumeUp) {
        CallShortcut fallback = volumeUp ? CAPTURE : END;
        String id = preferences.getString(actionKey(volumeUp), fallback.id);
        CallShortcut action = fromId(id);
        return action == null ? fallback : action;
    }

    static CallShortcut fromId(String id) {
        for (CallShortcut action : values()) if (action.id.equals(id)) return action;
        return null;
    }

    static String actionKey(boolean volumeUp) {
        return volumeUp ? "call_volume_up_action" : "call_volume_down_action";
    }

    static String messageKey(boolean volumeUp) {
        return volumeUp ? "call_volume_up_message" : "call_volume_down_message";
    }
}
