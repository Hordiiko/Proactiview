// WebRTC carries continuous audio. Observe the remote signal without changing its playback route.
function makeReplyPause(player, onMuted) {
    let analyser, samples, lastVoice = -Infinity, timer, source, context;
    let paused = false, draining = false, ownsContext = false;
    function update() {
        if (!analyser) return;
        const now = performance.now();
        analyser.getFloatTimeDomainData(samples);
        if (samples.some(value => Math.abs(value) > 0.005)) lastVoice = now;
        if (paused && draining && now - lastVoice >= 550) {
            draining = false;
            player.muted = true;
            onMuted();
        }
    }
    return {
        attach(stream, existingContext) {
            this.detach();
            try {
                ownsContext = !existingContext;
                context = existingContext || new AudioContext();
                source = context.createMediaStreamSource(stream);
                analyser = context.createAnalyser();
                analyser.fftSize = 2048;
                samples = new Float32Array(analyser.fftSize);
                source.connect(analyser);
                context.resume().catch(() => {});
                timer = setInterval(update, 40);
            } catch {
                this.detach();
            }
            player.muted = paused;
        },
        detach() {
            clearInterval(timer);
            source?.disconnect();
            if (ownsContext && context) context.close().catch(() => {});
            context = null;
            ownsContext = false;
            source = analyser = null;
            lastVoice = -Infinity;
            draining = false;
        },
        set(value) {
            if (value === paused) return;
            update();
            paused = value;
            draining = value && performance.now() - lastVoice < 550;
            player.muted = paused && !draining;
            if (player.muted) onMuted();
        },
        get muted() { return paused && !draining; }
    };
}
