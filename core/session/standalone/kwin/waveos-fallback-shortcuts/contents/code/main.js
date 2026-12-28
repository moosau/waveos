// WaveOS shell global shortcuts. KWin invokes the shell's D-Bus interface.
registerShortcut("WaveOS: Search", "WaveOS: Search", "Meta+Space", function() {
    callDBus("org.waveos.FallbackShell", "/waveos", "org.waveos.FallbackShell", "toggleSpotlight");
});

registerShortcut("WaveOS: Overview", "WaveOS: Overview", "Meta+Up", function() {
    callDBus("org.waveos.FallbackShell", "/waveos", "org.waveos.FallbackShell", "openMissionControl");
});

registerShortcut("WaveOS: Control Center", "WaveOS: Control Center", "Meta+C", function() {
    callDBus("org.waveos.FallbackShell", "/waveos", "org.waveos.FallbackShell", "toggleControlCenter");
});
