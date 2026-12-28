pragma Singleton
import QtQuick
import WaveOS.Design

// Geometry shared by top-level windows, sidebars and floating toolbars.
// The generated kit owns the raw sizes. Keep derived positions here.
QtObject {
    readonly property int toolbarHeight: Tokens.windowLooks.toolbar.height
    readonly property real toolbarCenter: toolbarHeight / 2
    readonly property int gap: Tokens.windowLooks.toolbar.spacing
    readonly property int controlsInset: Tokens.sidebarLooks.panel.margin + Tokens.sidebarLooks.panel.controlsInset
    readonly property int firstLight: controlsInset + Tokens.windowLooks.standard.padding
    readonly property int controlsWidth: 2 * Tokens.windowLooks.standard.padding
        + 3 * Tokens.windowLooks.standard.size + 2 * Tokens.windowLooks.standard.spacing
    readonly property int afterControls: controlsInset + controlsWidth + gap
    readonly property int actionSize: Tokens.xlMetrics.globalHeight
    readonly property int body: Tokens.mediumMetrics.globalFontSize
    readonly property int caption: Tokens.smallMetrics.globalFontSize
    readonly property int sidebarMargin: Tokens.sidebarLooks.panel.margin
    function radiusFor(window: var): real {
        return window && (window.visibility === Window.Maximized || window.visibility === Window.FullScreen)
            ? 0 : Tokens.windowRadius;
    }
    function togglePosition(edge, size) {
        return Math.max(afterControls, edge - gap - size);
    }
    function sidebarWidth(preferred, available, minimumContent) {
        return Math.min(preferred, Math.max(0, available - minimumContent));
    }
}
