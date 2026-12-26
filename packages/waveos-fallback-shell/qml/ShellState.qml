pragma Singleton
import QtQuick

// Shared UI state for all WaveOS Shell layer windows (top bar, dock, overlay).
QtObject {
    id: root

    // Active overlay panel: "" (closed), "controlCenter", "notificationCenter",
    // "spotlight", "missionControl", "waveosMenu", "appMenu", "fileMenu",
    // "editMenu", "viewMenu", "windowMenu", "helpMenu", "about", "confirm"
    property string panel: ""
    property real menuX: 8
    property string aboutTitle: "WaveOS"
    property string aboutSubtitle: "WaveOS"
    property string confirmKind: "restart"
    property string returnPanel: ""

    // Shell preferences
    property bool dockVisible: true
    property bool dockMagnify: true

    readonly property bool anyPanelOpen: panel !== ""

    function isMenu(p) {
        return p === "waveosMenu" || p === "appMenu" || p === "fileMenu" || p === "editMenu"
            || p === "viewMenu" || p === "goMenu" || p === "windowMenu" || p === "helpMenu";
    }

    function menuFor(name, x) {
        if (root.panel === name) {
            root.panel = "";
        } else {
            root.panel = name;
            root.menuX = x;
        }
    }

    function hoverMenu(name, x) {
        if (root.isMenu(root.panel) && root.panel !== name) {
            root.panel = name;
            root.menuX = x;
        }
    }

    function togglePanel(name) {
        root.returnPanel = "";
        root.panel = (root.panel === name) ? "" : name;
    }

    function openPanel(name) {
        root.returnPanel = "";
        root.panel = name;
    }

    function closePanels() {
        root.returnPanel = "";
        root.panel = "";
    }

    function showAbout(title, subtitle) {
        root.returnPanel = root.isMenu(root.panel) ? root.panel : "";
        root.aboutTitle = title || "WaveOS";
        root.aboutSubtitle = subtitle || "";
        root.panel = "about";
    }

    function openConfirm(kind) {
        root.returnPanel = root.isMenu(root.panel) || root.panel === "about" ? root.panel : "";
        root.confirmKind = kind;
        root.panel = "confirm";
    }

    function cancelSubPanel() {
        root.panel = root.returnPanel;
        root.returnPanel = "";
    }
}
