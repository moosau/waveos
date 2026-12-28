pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Search results, as WaveOS's Store shows them: Results for “…”, a segmented control
// choosing where to look (Ubuntu's catalogue and the Snap Store), a hairline, and the apps found in two columns, each its icon, name,
// summary and developer with Get at the right, and its first screenshot under them.
Page {
    id: page

    property string text
    // 0: Ubuntu's catalogue; 1: the Snap Store.
    property int source: 0
    property var snaps: []
    property bool snapsAsked: false
    property bool snapsCame: false

    readonly property var debs: store.ready ? store.search(text) : []
    readonly property var found: source === 0 ? debs : snaps
    readonly property real columnWidth: (bodyWidth - Look.columnGap) / 2
    // Each row of two as tall as its results need: with a screenshot under them, the App
    // Store's pitch; with none, only the rows' own height.
    readonly property var rowTops: {
        const tops = [0];
        for (let i = 0; i < found.length; i += 2) {
            const shot = (found[i].screenshot || "") !== "" || (i + 1 < found.length && (found[i + 1].screenshot || "") !== "");
            tops.push(tops[tops.length - 1] + (shot ? Look.resultPitch : Look.resultShotTop));
        }
        return tops;
    }
    // The segment was chosen by hand: it is not changed for the person any more.
    property bool chosen: false

    title: "Results for “" + text + "”"
    loaded: source === 0 ? store.ready : snapsCame

    // Nothing in Ubuntu's catalogue (Firefox is only a snap): the Snap Store's results.
    readonly property bool catalogueEmpty: store.ready && debs.length === 0
    onCatalogueEmptyChanged: if (catalogueEmpty && store.hasSnaps) source = 1
    Component.onCompleted: {
        if (catalogueEmpty && store.hasSnaps)
            source = 1;
        // The Snap Store is asked at once, in the background.
        if (store.hasSnaps && !snapsAsked) {
            snapsAsked = true;
            store.searchSnaps(text);
        }
    }

    onSourceChanged: {
        if (source === 1 && !snapsAsked) {
            snapsAsked = true;
            store.searchSnaps(text);
        }
    }
    Connections {
        target: store
        function onSnapsFound(text, apps) {
            if (text === page.text) {
                page.snaps = apps;
                page.snapsCame = true;
                // A snap called just what was typed, and no app of the catalogue that is
                // (Firefox is only a snap): the Snap Store's results, unless chosen.
                const word = text.trim().toLowerCase();
                const named = (a) => (a.name || "").toLowerCase() === word || (a.package || "").toLowerCase() === word;
                if (!page.chosen && page.source === 0 && apps.some(named) && !page.debs.some(named))
                    page.source = 1;
            }
        }
    }

    // Where to look.
    Item {
        width: page.bodyWidth
        height: Look.segmentTop + Look.segmentHeight + Look.segmentRule + 1

        Rectangle {
            id: track
            y: Look.segmentTop
            width: segments.width
            height: Look.segmentHeight
            radius: height / 2
            color: Tokens.dark ? Look.segmentTrackDark : Look.segmentTrackLight

            Row {
                id: segments

                Repeater {
                    model: store.hasSnaps ? ["Ubuntu Apps", "Snaps"] : ["Ubuntu Apps"]

                    Rectangle {
                        id: segment
                        required property string modelData
                        required property int index
                        width: label.implicitWidth + 2 * Look.segmentPadding
                        height: Look.segmentHeight
                        radius: height / 2
                        color: page.source === index ? Tokens.colors.accent : "transparent"

                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: segment.modelData
                            color: page.source === segment.index ? "white" : Tokens.colors.labelsPrimary
                            font.pixelSize: Look.segmentSize
                            font.weight: Font.Medium
                        }
                        ActionArea {
                            label: segment.modelData
                            onClicked: {
                                page.chosen = true;
                                page.source = segment.index;
                            }
                        }
                    }
                }
            }
        }
        Hairline {
            y: track.y + track.height + Look.segmentRule
            width: parent.width
        }
    }

    Item { width: 1; height: Look.resultsTop }

    Item {
        width: page.bodyWidth
        height: page.rowTops[page.rowTops.length - 1]

        Repeater {
            model: page.found

            Result {
                required property var modelData
                required property int index
                x: (index % 2) * (page.columnWidth + Look.columnGap)
                y: page.rowTops[Math.floor(index / 2)]
                width: page.columnWidth
                app: modelData
            }
        }
    }

    // Nothing found.
    Item {
        visible: page.loaded && page.found.length === 0
        width: page.bodyWidth
        height: Math.max(200, page.height - 260)

        Column {
            anchors.centerIn: parent
            spacing: 6

            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "magnifier"
                size: Look.emptyGlyph
                color: Tokens.colors.labelsSecondary
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No Results"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Look.sectionTitleSize
                font.weight: Font.Bold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: page.source === 0 && store.hasSnaps ? "Try the Snap Store, or another word." : "Try another word."
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Look.summarySize
            }
        }
    }

    // One app found.
    component Result: Item {
        id: result
        required property var app

        height: Look.resultPitch

        ActionArea {
            label: result.app.name || "Open App"
            onClicked: page.host.openApp(result.app.key)
        }
        Item {
            width: Look.resultIconBox
            height: Look.resultIconBox

            AppIcon {
                anchors.centerIn: parent
                size: Look.resultIconSize
                source: result.app.icon || ""
            }
        }
        Text {
            x: Look.resultNameX
            y: Look.resultNameBaseline - baselineOffset
            width: button.x - x - 12
            text: result.app.name || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Look.resultNameSize
            font.weight: Font.Medium
        }
        Text {
            x: Look.resultNameX
            y: Look.resultSummaryBaseline - baselineOffset
            width: button.x - x - 12
            text: result.app.summary || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.summarySize
        }
        Text {
            x: Look.resultNameX
            y: Look.resultDeveloperBaseline - baselineOffset
            width: button.x - x - 12
            text: result.app.developer || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsTertiary
            font.pixelSize: Look.dateSize
        }
        GetButton {
            id: button
            appKey: result.app.key
            anchors.right: parent.right
            y: Look.resultButtonCentre - height / 2
        }
        Shot {
            visible: (result.app.screenshot || "") !== ""
            x: Look.resultShotX
            y: Look.resultShotTop
            width: Look.resultShotWidth
            height: Look.resultShotHeight
            source: result.app.screenshot || ""
            icon: result.app.icon || ""
        }
    }
}
