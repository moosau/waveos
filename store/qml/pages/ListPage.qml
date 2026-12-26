pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Every app of a category, or of a list's See All: the list's name, and its apps in two
// columns of rows. A long list shows more as it is scrolled to its end.
Page {
    id: page

    property var packages: []
    property var categories: []
    // How many are shown; more are added near the end.
    property int shown: 40

    readonly property var all: !store.ready ? []
        : packages && packages.length > 0 ? store.apps(packages) : store.inCategories(categories, 0)

    loaded: store.ready
    onContentYChanged: {
        if (contentY + height > contentHeight - 600 && shown < all.length)
            shown += 40;
    }

    Item { width: 1; height: Look.sectionRowsGap }

    AppGrid {
        width: page.bodyWidth
        apps: page.all.slice(0, page.shown)
        onChosen: (key) => page.host.openApp(key)
    }
}
