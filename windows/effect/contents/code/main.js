/*
    How a window arrives and leaves, as measured from screen recordings (60 frames a
    second, 2x). Taken from KWin's own "scale" effect (SPDX-FileCopyrightText: 2018, 2021
    Vlad Zahorodnii), whose curves are fixed (out-cubic in, in-cubic out) and whose one
    duration serves both ways; WaveOS does neither.

    Closing (Files, 19.6 s of the recording): the window fades out at once and shrinks a
    little, front-loaded: 55% left after 2 frames, 22% after 3, 9% after 6, 3% after 9,
    gone by 12 (200 ms). An out-quart curve over 220 ms lands on every one of those within
    a few percent; the edges move in by 20 of 1830 pixels, a scale of 0.97.

    Opening (Terminal, 29.0 s; Messages, 20.0 s): the window grows into place on a curve
    that is half-way there after 4 frames, nine tenths after 11 and settled after 26
    (430 ms). An out-quart curve over 420 ms gives 50% at 67 ms and 90% at 184 ms, the
    same. A window grows from where it came from and is
    solid all the way; a window that comes from nowhere grows from nine tenths and fades in
    over the first third of the time, so it never shows through for long.

    SPDX-License-Identifier: GPL-2.0-or-later
*/

"use strict";

const openDuration = 420;
const openScale = 0.9;
const openFadeDuration = 140;
const closeDuration = 220;
const closeScale = 0.97;

const blacklist = {
    // The logout screen has to be animated only by the logout effect.
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],

    // The splash screen has to be animated only by the login effect.
    "ksplashqml ksplashqml": [],

    "spectacle org.kde.spectacle": ["region-editor"],
};

class WaveOSWindowOpen {
    constructor() {
        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.cleanupForcedRoles.bind(this));
        effects.windowAdded.connect(this.slotWindowAdded.bind(this));
        effects.windowClosed.connect(this.slotWindowClosed.bind(this));
        effects.windowDataChanged.connect(this.slotWindowDataChanged.bind(this));

        this.loadConfig();
    }

    // The global speed of animations (AnimationDurationFactor in kdeglobals) still applies.
    loadConfig() {
        this.openDuration = animationTime(openDuration);
        this.openFadeDuration = animationTime(openFadeDuration);
        this.closeDuration = animationTime(closeDuration);
    }

    static isAnimatedWindow(window) {
        // Most of plasmashell's windows are animated by the shell itself; one with a frame
        // is a settings window or a dialog and is animated here.
        if (window.windowClass == "plasmashell plasmashell"
                || window.windowClass == "plasmashell org.kde.plasmashell") {
            return window.hasDecoration;
        }

        const blacklistedTags = blacklist[window.windowClass];
        if (blacklistedTags && (blacklistedTags.length === 0 || blacklistedTags.includes(window.tag))) {
            return false;
        }

        if (window.hasDecoration) {
            return true;
        }

        // Not combo box lists, tooltips, menus and the like.
        if (window.popupWindow) {
            return false;
        }

        // Nor the outline of a window being placed, nor the lock screen.
        if (window.lockScreen || window.outline) {
            return false;
        }

        // Override-redirect windows belong to other effects.
        if (!window.managed) {
            return false;
        }

        return window.normalWindow || window.dialog;
    }

    setupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, true);
        window.setData(Effect.WindowForceBlurRole, true);
    }

    cleanupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, null);
        window.setData(Effect.WindowForceBlurRole, null);
    }

    slotWindowAdded(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!WaveOSWindowOpen.isAnimatedWindow(window)) {
            return;
        }
        if (!window.visible) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }
        this.setupForcedRoles(window);
        window.waveosOpenAnimation = animate({
            window: window,
            curve: QEasingCurve.OutQuart,
            duration: this.openDuration,
            animations: [
                {
                    type: Effect.Scale,
                    from: openScale
                },
                {
                    type: Effect.Opacity,
                    duration: this.openFadeDuration,
                    from: 0
                }
            ]
        });
    }

    slotWindowClosed(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!WaveOSWindowOpen.isAnimatedWindow(window)) {
            return;
        }
        if (!window.visible || window.skipsCloseAnimation) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        if (window.waveosOpenAnimation) {
            cancel(window.waveosOpenAnimation);
            delete window.waveosOpenAnimation;
        }
        this.setupForcedRoles(window);
        window.waveosCloseAnimation = animate({
            window: window,
            curve: QEasingCurve.OutQuart,
            duration: this.closeDuration,
            animations: [
                {
                    type: Effect.Scale,
                    to: closeScale
                },
                {
                    type: Effect.Opacity,
                    to: 0
                }
            ]
        });
    }

    slotWindowDataChanged(window, role) {
        if (role == Effect.WindowAddedGrabRole) {
            if (window.waveosOpenAnimation && effect.isGrabbed(window, role)) {
                cancel(window.waveosOpenAnimation);
                delete window.waveosOpenAnimation;
                this.cleanupForcedRoles(window);
            }
        } else if (role == Effect.WindowClosedGrabRole) {
            if (window.waveosCloseAnimation && effect.isGrabbed(window, role)) {
                cancel(window.waveosCloseAnimation);
                delete window.waveosCloseAnimation;
                this.cleanupForcedRoles(window);
            }
        }
    }
}

new WaveOSWindowOpen();
