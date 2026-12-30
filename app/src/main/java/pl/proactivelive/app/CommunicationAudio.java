package pl.proactivelive.app;

import android.content.Context;
import android.media.AudioDeviceCallback;
import android.media.AudioDeviceInfo;
import android.media.AudioManager;
import android.media.AudioFocusRequest;
import android.media.AudioAttributes;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;

import java.util.function.Consumer;

final class CommunicationAudio extends AudioDeviceCallback {
    private final AudioManager audio;
    private boolean closed;
    private boolean routeRequested;
    private boolean previousSpeakerphone;
    private final Runnable interrupted;
    private final Runnable resumed;
    private AudioManager.OnModeChangedListener modeListener;
    private final AudioFocusRequest focusRequest;
    private boolean focusInterrupted;
    private boolean phoneModeActive;
    private boolean interruptionReported;

    @SuppressWarnings("deprecation")
    CommunicationAudio(Context context, Runnable interrupted, Runnable resumed, Consumer<Boolean> duck) {
        audio = context.getSystemService(AudioManager.class);
        this.interrupted = interrupted;
        this.resumed = resumed;
        AudioManager.OnAudioFocusChangeListener focusListener = change -> {
            if (closed) return;
            if (change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK) duck.accept(true);
            else if (change == AudioManager.AUDIOFOCUS_GAIN) duck.accept(false);
            focusInterrupted = nextFocusInterrupted(focusInterrupted, change);
            updateInterruption();
        };
        AudioAttributes attributes = new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build();
        focusRequest = new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes)
                .setOnAudioFocusChangeListener(focusListener)
                .build();
        audio.requestAudioFocus(focusRequest);
        if (Build.VERSION.SDK_INT < 31) previousSpeakerphone = audio.isSpeakerphoneOn();
        audio.setMode(AudioManager.MODE_IN_COMMUNICATION);
        if (Build.VERSION.SDK_INT >= 31) {
            modeListener = this::onAudioModeChanged;
            audio.addOnModeChangedListener(context.getMainExecutor(), modeListener);
        }
        updateRoute();
        audio.registerAudioDeviceCallback(this, new Handler(Looper.getMainLooper()));
    }

    static boolean nextFocusInterrupted(boolean previous, int change) {
        // TalkBack może poprosić o ściszenie w trakcie komunikatu o pauzie.
        // Taki sygnał nie kończy wypowiedzi ani nie cofa trwającej przerwy.
        return switch (change) {
            case AudioManager.AUDIOFOCUS_LOSS, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> true;
            case AudioManager.AUDIOFOCUS_GAIN -> false;
            default -> previous;
        };
    }

    private void onAudioModeChanged(int mode) {
        phoneModeActive = isPhoneMode(mode);
        updateInterruption();
    }

    private void updateInterruption() {
        if (closed) return;
        boolean shouldInterrupt = focusInterrupted || phoneModeActive;
        if (shouldInterrupt == interruptionReported) return;
        interruptionReported = shouldInterrupt;
        if (shouldInterrupt) interrupted.run();
        else resumed.run();
    }

    static boolean isPhoneMode(int mode) {
        return mode == AudioManager.MODE_RINGTONE || mode == AudioManager.MODE_IN_CALL;
    }

    @Override
    public void onAudioDevicesAdded(AudioDeviceInfo[] devices) {
        updateRoute();
    }

    @Override
    public void onAudioDevicesRemoved(AudioDeviceInfo[] devices) {
        updateRoute();
    }

    @SuppressWarnings("deprecation")
    private void updateRoute() {
        if (closed) return;
        if (Build.VERSION.SDK_INT >= 31) {
            AudioDeviceInfo current = audio.getCommunicationDevice();
            if (current != null && isExternal(current)) return;
            AudioDeviceInfo speaker = null;
            for (AudioDeviceInfo device : audio.getAvailableCommunicationDevices()) {
                if (isExternal(device)) {
                    if (audio.setCommunicationDevice(device)) {
                        routeRequested = true;
                        return;
                    }
                } else if (device.getType() == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER) {
                    speaker = device;
                }
            }
            if (speaker != null && (current == null || current.getId() != speaker.getId())) {
                routeRequested |= audio.setCommunicationDevice(speaker);
            }
        } else {
            boolean useSpeaker = true;
            for (AudioDeviceInfo device : audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)) {
                if (isExternal(device)) {
                    useSpeaker = false;
                    break;
                }
            }
            audio.setSpeakerphoneOn(useSpeaker);
        }
    }

    private boolean isExternal(AudioDeviceInfo device) {
        int type = device.getType();
        if (Build.VERSION.SDK_INT >= 31 && (type == AudioDeviceInfo.TYPE_BLE_HEADSET
                || type == AudioDeviceInfo.TYPE_BLE_SPEAKER)) return true;
        if (Build.VERSION.SDK_INT >= 28 && type == AudioDeviceInfo.TYPE_HEARING_AID) return true;
        return type == AudioDeviceInfo.TYPE_WIRED_HEADSET || type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES
                || type == AudioDeviceInfo.TYPE_USB_HEADSET || type == AudioDeviceInfo.TYPE_USB_DEVICE
                || type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO || type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP;
    }

    @SuppressWarnings("deprecation")
    void close() {
        closed = true;
        if (Build.VERSION.SDK_INT >= 31 && modeListener != null) {
            audio.removeOnModeChangedListener(modeListener);
        }
        audio.abandonAudioFocusRequest(focusRequest);
        audio.unregisterAudioDeviceCallback(this);
        if (Build.VERSION.SDK_INT >= 31) {
            if (routeRequested) audio.clearCommunicationDevice();
        } else {
            audio.setSpeakerphoneOn(previousSpeakerphone);
        }
        audio.setMode(AudioManager.MODE_NORMAL);
    }
}
