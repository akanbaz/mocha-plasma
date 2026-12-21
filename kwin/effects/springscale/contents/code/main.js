/*
    Spring Scale: a variant of KWin's Scale effect (GPL-2.0-or-later,
    (c) Vlad Zahorodnii) with a slight OutBack overshoot on open and a
    quicker ease-in on close. All durations are scaled by the global
    animation speed (animationTime).
*/
"use strict";

const blacklist = {
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],
    "ksplashqml ksplashqml": [],
    "spectacle org.kde.spectacle": ["region-editor"],
};

class SpringScaleEffect {
    constructor() {
        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.cleanupForcedRoles.bind(this));
        effects.windowAdded.connect(this.slotWindowAdded.bind(this));
        effects.windowClosed.connect(this.slotWindowClosed.bind(this));
        effects.windowDataChanged.connect(this.slotWindowDataChanged.bind(this));
        this.loadConfig();
    }

    loadConfig() {
        this.openDuration  = animationTime(effect.readConfig("OpenDuration", 400));
        this.fadeDuration  = animationTime(effect.readConfig("FadeDuration", 240));
        this.closeDuration = animationTime(effect.readConfig("CloseDuration", 240));
        this.inScale  = effect.readConfig("InScale", 0.88);
        this.outScale = effect.readConfig("OutScale", 0.92);
    }

    static isScaleWindow(window) {
        if (window.windowClass == "plasmashell plasmashell"
                || window.windowClass == "plasmashell org.kde.plasmashell") {
            return window.hasDecoration;
        }
        const tags = blacklist[window.windowClass];
        if (tags && (tags.length === 0 || tags.includes(window.tag))) {
            return false;
        }
        if (window.hasDecoration) {
            return true;
        }
        if (window.popupWindow || window.lockScreen || window.outline || !window.managed) {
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
        if (effects.hasActiveFullScreenEffect || !SpringScaleEffect.isScaleWindow(window)
                || !window.visible || effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }
        this.setupForcedRoles(window);
        window.springInAnimation = animate({
            window: window,
            animations: [
                { type: Effect.Scale, from: this.inScale, curve: QEasingCurve.OutBack, duration: this.openDuration },
                { type: Effect.Opacity, from: 0, curve: QEasingCurve.OutCubic, duration: this.fadeDuration }
            ]
        });
    }

    slotWindowClosed(window) {
        if (effects.hasActiveFullScreenEffect || !SpringScaleEffect.isScaleWindow(window)
                || !window.visible || window.skipsCloseAnimation
                || effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        if (window.springInAnimation) {
            cancel(window.springInAnimation);
            delete window.springInAnimation;
        }
        this.setupForcedRoles(window);
        window.springOutAnimation = animate({
            window: window,
            curve: QEasingCurve.InCubic,
            duration: this.closeDuration,
            animations: [
                { type: Effect.Scale, to: this.outScale },
                { type: Effect.Opacity, to: 0 }
            ]
        });
    }

    slotWindowDataChanged(window, role) {
        if (role == Effect.WindowAddedGrabRole) {
            if (window.springInAnimation && effect.isGrabbed(window, role)) {
                cancel(window.springInAnimation);
                delete window.springInAnimation;
                this.cleanupForcedRoles(window);
            }
        } else if (role == Effect.WindowClosedGrabRole) {
            if (window.springOutAnimation && effect.isGrabbed(window, role)) {
                cancel(window.springOutAnimation);
                delete window.springOutAnimation;
                this.cleanupForcedRoles(window);
            }
        }
    }
}

new SpringScaleEffect();
