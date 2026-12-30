package pl.proactivelive.app;

abstract class LiveSession {
    abstract void start(String key);
    abstract void close();
    abstract int replaceMicrophone();
    abstract int replaceCamera();
    abstract GeminiLive.MediaTokens pauseInputs();
    void setInterrupted(boolean interrupted) {}
    abstract boolean audio(int token, byte[] pcm, int length);
    abstract void video(int token, byte[] jpeg);
    abstract boolean sendText(String text);
}
