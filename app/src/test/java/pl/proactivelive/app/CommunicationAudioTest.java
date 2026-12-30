package pl.proactivelive.app;

import android.media.AudioManager;

import org.junit.Test;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class CommunicationAudioTest {
    @Test
    public void komunikatTalkBackNiePrzerywaOdpowiedziPoPotrzasnieciu() {
        var reply = new ResponsePause();
        byte[] voice = {0, 3};
        assertTrue(reply.accept(voice, 100));
        reply.pause(120);
        boolean paused = CommunicationAudio.nextFocusInterrupted(
                false, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK);
        assertFalse(paused);
        if (paused) reply.endReply();
        assertTrue(reply.accept(voice, 180));
        assertFalse(CommunicationAudio.nextFocusInterrupted(paused, AudioManager.AUDIOFOCUS_GAIN));
        reply.endReply();
        assertFalse(reply.accept(voice, 300));
        reply.resume();
        assertTrue(reply.accept(voice, 350));
    }

    @Test
    public void sciszenieNieOdblokowujeDzwiekuPoUtracieFokusu() {
        for (int loss : new int[]{AudioManager.AUDIOFOCUS_LOSS, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT}) {
            boolean paused = CommunicationAudio.nextFocusInterrupted(false, loss);
            assertTrue(paused);
            paused = CommunicationAudio.nextFocusInterrupted(
                    paused, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK);
            assertTrue(paused);
            assertFalse(CommunicationAudio.nextFocusInterrupted(paused, AudioManager.AUDIOFOCUS_GAIN));
        }
    }

    @Test
    public void wykrywaTrybyPolaczeniaTelefonicznego() {
        assertTrue(CommunicationAudio.isPhoneMode(AudioManager.MODE_RINGTONE));
        assertTrue(CommunicationAudio.isPhoneMode(AudioManager.MODE_IN_CALL));
    }

    @Test
    public void nieMyliTrybuAplikacjiZPolaczeniemTelefonicznym() {
        assertFalse(CommunicationAudio.isPhoneMode(AudioManager.MODE_NORMAL));
        assertFalse(CommunicationAudio.isPhoneMode(AudioManager.MODE_IN_COMMUNICATION));
    }
}
