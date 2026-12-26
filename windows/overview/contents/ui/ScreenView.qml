import QtQuick
import org.kde.kwin as KWinComponents
import org.kde.kwin.private.effects

// One screen's Overview: the wallpaper, the desktops bar along the top (Overview
// only), the windows spread out in the room under it, and the Dock where it is.
// The figures are measured off WaveOS's Overview (at 2880 x 1800, shown at 1440 x 900).
Item {
    id: view

    readonly property QtObject effect: KWinComponents.SceneView.effect
    readonly property QtObject targetScreen: KWinComponents.SceneView.screen
    readonly property bool organized: effect.activated
    readonly property bool appOnly: effect.mode === "app"

    // The room the Dock takes at the bottom, which the windows keep out of: its plate 74
    // high and a margin over it.
    readonly property int dockRoom: 96
    // The desktops bar shut (the names alone) and open (their pictures).
    readonly property int barShut: 34
    readonly property int barOpen: 146

    focus: true
    Keys.onEscapePressed: effect.deactivate()

    // The wallpaper of the desktop in use; App Windows dims it, as WaveOS does.
    KWinComponents.DesktopBackground {
        anchors.fill: parent
        activity: KWinComponents.Workspace.currentActivity
        desktop: KWinComponents.Workspace.currentDesktop
        outputName: view.targetScreen.name
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: view.appOnly && view.organized ? 0.35 : 0
        Behavior on opacity {
            NumberAnimation { duration: view.effect.animationDuration; easing.type: Easing.OutCubic }
        }
    }
    // A click on the wallpaper goes back.
    TapHandler {
        onTapped: view.effect.deactivate()
    }

    KWinComponents.WindowModel {
        id: stack
    }

    // The windows, laid out by KWin's own placement (ExpoLayout) in the room under the bar
    // and over the Dock; each goes from where it is to its place as the view opens.
    ExpoLayout {
        id: expo
        x: 48
        y: view.appOnly ? 48 : view.barShut + 28
        width: parent.width - 96
        height: parent.height - y - view.dockRoom
        placementMode: ExpoLayout.Rows

        Instantiator {
            asynchronous: true
            model: KWinComponents.WindowFilterModel {
                activity: KWinComponents.Workspace.currentActivity
                desktop: KWinComponents.Workspace.currentDesktop
                screenName: view.targetScreen.name
                windowModel: stack
                minimizedWindows: false
                windowType: ~KWinComponents.WindowFilterModel.Dock
                    & ~KWinComponents.WindowFilterModel.Desktop
                    & ~KWinComponents.WindowFilterModel.Notification
                    & ~KWinComponents.WindowFilterModel.CriticalNotification
            }
            delegate: WindowCell {
                layout: expo
                container: view
                organized: view.organized
                animationDuration: view.effect.animationDuration
                // App Windows: only the front app's windows.
                shown: !view.appOnly || (KWinComponents.Workspace.activeWindow !== null
                    && KWinComponents.Workspace.activeWindow.resourceName === window.resourceName)
                onChosen: view.effect.deactivate()
            }
            onObjectAdded: (index, object) => object.parent = expo
            onObjectRemoved: (index, object) => object.parent = null
        }
    }

    // The Dock stays where it is, over everything, as in WaveOS (the windows of the Dock
    // type in the lower half of the screen; the menu bar, at the top, is hidden).
    Instantiator {
        model: KWinComponents.WindowFilterModel {
            screenName: view.targetScreen.name
            windowModel: stack
            windowType: KWinComponents.WindowFilterModel.Dock
        }
        KWinComponents.WindowThumbnail {
            wId: model.window.internalId
            x: model.window.x - view.targetScreen.geometry.x
            y: model.window.y - view.targetScreen.geometry.y
            width: model.window.width
            height: model.window.height
            z: 1000
            visible: model.window.y - view.targetScreen.geometry.y > view.targetScreen.geometry.height / 2
        }
        onObjectAdded: (index, object) => object.parent = view
    }

    SpacesBar {
        visible: !view.appOnly
        width: parent.width
        z: 900
        targetScreen: view.targetScreen
        shutHeight: view.barShut
        openHeight: view.barOpen
        shown: view.organized
        animationDuration: view.effect.animationDuration
        onChosen: view.effect.deactivate()
    }

    Component.onCompleted: forceActiveFocus()
}
