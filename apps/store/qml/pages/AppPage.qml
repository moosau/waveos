pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// An app's page, as WaveOS's Store has it: its icon, name and summary with Get (Open,
// Update) under them; a row of facts; its screenshots to page through; its description with
// the developer's links beside it; What's New; Information; and more apps of its kind.
// Everything on it is the app's own, from Ubuntu's catalogue and the package manager, or
// from the Snap Store; there are no ratings or reviews, having nowhere to come from.
Page {
    id: page

    required property string appKey
    readonly property var app: (store.ready, store.revision, store.app(appKey))
    property var details: ({})
    readonly property string appState: (store.revision, store.stateOf(appKey))
    // What Share's Copy Link copies: a snap's page on the Snap Store, otherwise the app's
    // website.
    readonly property string shareLink: app.kind === "snap" && app.key ? "https://snapcraft.io/" + app.key.replace(/^snap:/, "") : (app.homepage || "")
    // Get has gone under the top of the window: the window shows the app's bar.
    readonly property bool scrolledPast: contentY > Look.headerButtonY + Look.bigButtonHeight - Look.edgeFade / 2

    readonly property var category: {
        const theirs = app.categories || [];
        for (const c of Picks.categories) {
            if (c.categories.some(x => theirs.indexOf(x) >= 0))
                return c;
        }
        return null;
    }
    readonly property real bytes: details.size || app.size || 0
    readonly property var sizeParts: Look.sizeParts(bytes)
    readonly property string version: details.version || app.version || ""
    readonly property string licence: app.license || details.license || ""

    titled: false
    loaded: store.ready

    // How big it is, once the catalogue is there to say which package it is.
    readonly property bool storeReady: store.ready
    onStoreReadyChanged: if (storeReady) store.fetchDetails(appKey)
    Component.onCompleted: if (storeReady) store.fetchDetails(appKey)
    Connections {
        target: store
        function onDetailsFetched(key, values) {
            if (key === page.appKey)
                page.details = values;
        }
    }

    // ---- the top -----------------------------------------------------------------------

    Item {
        width: page.bodyWidth
        height: Look.headerRule + 1

        AppIcon {
            x: Look.headerIconX
            y: Look.headerIconY
            size: Look.headerIconSize
            source: page.app.icon || ""
        }
        Text {
            x: Look.headerTextX
            y: Look.headerNameBaseline - baselineOffset
            width: parent.width - x
            text: page.app.name || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Look.headerNameSize
            font.weight: Font.Bold
        }
        Text {
            x: Look.headerTextX
            y: Look.headerSummaryBaseline - baselineOffset
            width: parent.width - x
            text: page.app.summary || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Look.headerSummarySize
        }
        Row {
            x: Look.headerTextX
            y: Look.headerButtonY
            spacing: 12

            GetButton {
                appKey: page.appKey
                prominent: true
            }
            // Removing it: there is no Files way to remove a package, so a quiet second button.
            Rectangle {
                visible: page.appState === "installed" || page.appState === "update"
                width: removeLabel.implicitWidth + 2 * Look.buttonPadding
                height: Look.bigButtonHeight
                radius: height / 2
                color: removePress.pressed ? Qt.darker(Tokens.dark ? Look.buttonFillDark : Look.buttonFillLight, 1.06)
                                           : (Tokens.dark ? Look.buttonFillDark : Look.buttonFillLight)

                Text {
                    id: removeLabel
                    anchors.centerIn: parent
                    text: "Remove"
                    color: Tokens.colors.accent
                    font.pixelSize: Look.bigButtonFontSize
                    font.weight: Font.DemiBold
                }
                ActionArea {
                    label: qsTr("Remove")
                    id: removePress
                    onClicked: confirmRemove.open()
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: page.appState === "installing" || page.appState === "removing" || page.appState === "updating"
                text: page.appState === "installing" ? "Installing…" : page.appState === "removing" ? "Removing…" : "Updating…"
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Look.factNoteSize
            }
        }
        Hairline {
            y: Look.headerRule
            width: parent.width
        }
    }

    // ---- the facts -----------------------------------------------------------------------

    Item {
        id: facts
        width: page.bodyWidth
        height: Look.factsRule - Look.headerRule - 1

        readonly property var list: [
            { label: "Size", value: page.sizeParts[0] || "—", note: page.sizeParts[1] },
            { label: "Version", value: page.version.replace(/^\d+:/, "").replace(/[-+~].*$/, "") || "—", note: page.app.released ? Look.when(page.app.released) : "" },
            { label: "Category", symbol: page.category ? page.category.symbol : "store-categories", note: page.category ? page.category.title : "Other" },
            { label: "Developer", symbol: "store-account", note: page.app.developer || "Unknown" },
            { label: "Language", value: page.app.languages > 0 ? "EN" : "—", note: page.app.languages > 1 ? "+ " + (page.app.languages - 1) + " More" : "" },
            { label: "Source", value: page.app.kind === "snap" ? "Snap" : "Ubuntu", note: page.app.kind === "snap" ? "Snap Store" : (page.app.source || "").replace("Ubuntu ", "") },
        ]
        readonly property real cell: width / list.length

        Repeater {
            model: facts.list

            Item {
                id: fact
                required property var modelData
                required property int index
                x: index * facts.cell
                width: facts.cell
                height: parent.height

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Look.factLabelBaseline - Look.headerRule - 1 - baselineOffset
                    text: fact.modelData.label.toUpperCase()
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: Look.factLabelSize
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, parent.width - 12)
                    visible: !fact.modelData.symbol
                    y: Look.factValueBaseline - Look.headerRule - 1 - baselineOffset
                    text: fact.modelData.value || ""
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.factValueSize
                    font.weight: Font.Bold
                }
                SymbolIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !!fact.modelData.symbol
                    y: Look.factValueBaseline - Look.headerRule - 1 - 17
                    size: 20
                    source: fact.modelData.symbol ? Look.sym(fact.modelData.symbol) : ""
                    color: Tokens.colors.labelsSecondary
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, parent.width - 12)
                    y: Look.factNoteBaseline - Look.headerRule - 1 - baselineOffset
                    text: fact.modelData.note || ""
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.factNoteSize
                }
            }
        }
    }

    // ---- the screenshots -----------------------------------------------------------------

    Column {
        width: page.bodyWidth
        visible: gallery.count > 0

        Section {
            width: parent.width
            title: "Preview"
        }
        Item {
            width: parent.width
            height: Look.galleryHeight

            ListView {
                id: gallery
                anchors.fill: parent
                orientation: ListView.Horizontal
                spacing: Look.columnGap
                clip: false
                snapMode: ListView.SnapToItem
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 300
                model: page.app.gallery || (page.app.screenshots || []).map(u => ({ url: u }))
                readonly property real itemWidth: (width - Look.columnGap) / 2
                delegate: Shot {
                    required property var modelData
                    width: gallery.itemWidth
                    height: Look.galleryHeight
                    radius: Look.cardRadius
                    source: modelData.url || ""
                    icon: page.app.icon || ""
                }
                function flip(by) {
                    const step = itemWidth + spacing;
                    const at = Math.round(contentX / step) + by * 2;
                    const last = Math.max(0, count - 2);
                    contentX = Math.max(0, Math.min(last, at)) * step;
                }
                Behavior on contentX { NumberAnimation { duration: Motion.spatial; easing.type: Motion.outCubic } }
            }
            // The arrows, outside the page's edges.
            SymbolIcon {
                visible: gallery.contentX > 1
                x: -Look.pageMargin / 2 - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: Look.galleryArrow
                source: Look.sym("store-back")
                color: Tokens.colors.labelsSecondary
                ActionArea {
                    label: qsTr("Previous screenshot")
                    anchors.margins: -8
                    onClicked: gallery.flip(-1)
                }
            }
            SymbolIcon {
                visible: gallery.contentX + gallery.width < gallery.contentWidth - 1
                x: parent.width + Look.pageMargin / 2 - width / 2
                anchors.verticalCenter: parent.verticalCenter
                size: Look.galleryArrow
                source: Look.sym("store-forward")
                color: Tokens.colors.labelsSecondary
                ActionArea {
                    label: qsTr("Next screenshot")
                    anchors.margins: -8
                    onClicked: gallery.flip(1)
                }
            }
        }
        Item { width: 1; height: Look.afterPictures }
    }

    // ---- the description -----------------------------------------------------------------

    Item {
        width: page.bodyWidth
        height: Math.max(description.y + description.height, links.y + links.height) + Look.afterPictures
        visible: (page.app.description || "") !== ""

        Hairline { width: parent.width }

        MoreText {
            id: description
            x: Look.textInset
            y: 24
            width: parent.width * Look.bodyWidth
            text: page.app.description || ""
            styled: true
            lines: Look.bodyLines
            lineHeight: Look.bodyLine
            fontSize: Look.bodySize
        }
        Column {
            id: links
            anchors.right: parent.right
            anchors.rightMargin: Look.textInset
            y: 24
            spacing: 6

            Text {
                anchors.right: parent.right
                text: page.app.developer || ""
                color: Tokens.colors.accent
                font.pixelSize: Look.bodySize + 1
                ActionArea {
                    label: qsTr("Developer website")
                    enabled: !!page.app.homepage
                    onClicked: store.openUrl(page.app.homepage)
                }
            }
            LinkRow { label: "Website"; symbol: "store-website"; url: page.app.homepage || "" }
            LinkRow { label: "Support"; symbol: "store-support"; url: page.app.support || page.app.bugtracker || "" }
        }
    }

    // ---- What's New ----------------------------------------------------------------------

    Column {
        width: page.bodyWidth
        visible: (page.app.releaseNotes || "") !== "" || page.version !== ""

        Section {
            width: parent.width
            title: "What’s New"
        }
        Item {
            width: parent.width
            height: Math.max(notes.height, 40) + Look.afterPictures

            MoreText {
                id: notes
                x: Look.textInset
                width: parent.width * 0.7
                text: page.app.releaseNotes || "Version " + page.version + "."
                styled: true
                lines: 3
                lineHeight: Look.bodyLine
                fontSize: Look.bodySize
            }
            Column {
                anchors.right: parent.right
                anchors.rightMargin: Look.textInset
                Text {
                    anchors.right: parent.right
                    text: Look.when(page.app.released)
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.bodySize
                    lineHeightMode: Text.FixedHeight
                    lineHeight: Look.bodyLine
                }
                Text {
                    anchors.right: parent.right
                    text: page.version ? "Version " + page.version : ""
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.bodySize
                    lineHeightMode: Text.FixedHeight
                    lineHeight: Look.bodyLine
                }
            }
        }
    }

    // ---- Information ---------------------------------------------------------------------

    Column {
        width: page.bodyWidth

        Section {
            width: parent.width
            title: "Information"
        }
        Item {
            id: info
            width: parent.width
            readonly property var list: [
                ["Provider", page.app.developer || "Unknown"],
                ["Size", Look.size(page.bytes) || "—"],
                ["Category", page.category ? page.category.title : "Other"],
                ["Compatibility", "Works on this computer"],
                ["Languages", page.app.languages > 1 ? "English and " + (page.app.languages - 1) + " more" : "English"],
                ["Licence", page.licence || "Unknown"],
                ["Source", page.app.kind === "snap" ? "Snap Store" : (page.app.source || "Ubuntu")],
                ["Version", page.version || "—"],
            ]
            readonly property real cell: (width - Look.columnGap) / 2
            height: Math.ceil(list.length / 2) * Look.infoPitch

            Repeater {
                model: info.list

                Item {
                    id: pair
                    required property var modelData
                    required property int index
                    x: (index % 2) * (info.cell + Look.columnGap)
                    y: Math.floor(index / 2) * Look.infoPitch
                    width: info.cell
                    height: Look.infoPitch

                    Text {
                        y: 0
                        text: pair.modelData[0]
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Look.bodySize
                    }
                    Text {
                        y: Look.infoValueGap
                        width: parent.width
                        text: pair.modelData[1]
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: Look.bodySize
                    }
                }
            }
        }
        Hairline { width: parent.width }
        Row {
            topPadding: 14
            bottomPadding: 14
            spacing: info.cell + Look.columnGap - 200
            LinkRow { width: 200; leading: true; label: "Developer Website"; symbol: "store-website"; url: page.app.homepage || "" }
            LinkRow { width: 200; leading: true; label: "Report a Problem"; symbol: "store-support"; url: page.app.bugtracker || page.app.support || "" }
        }
    }

    // ---- more of its kind -----------------------------------------------------------------

    Column {
        width: page.bodyWidth
        readonly property var more: page.category && store.ready
            ? store.inCategories(page.category.categories, 4, [page.appKey]) : []
        visible: more.length > 0

        Section {
            width: parent.width
            title: page.category ? "More in " + page.category.title : ""
            link: "See All"
            onLinkClicked: page.host.openList(page.category.title, { categories: page.category.categories })
        }
        AppGrid {
            width: parent.width
            apps: parent.more
            onChosen: (key) => page.host.openApp(key)
        }
    }

    // A link with its symbol: at the right of the description (the word, then the symbol),
    // or under Information (the symbol, then the word).
    component LinkRow: Item {
        id: link
        property string label
        property string symbol
        property string url
        property bool leading: false
        visible: url !== ""
        implicitWidth: word.implicitWidth + 24
        implicitHeight: 22
        anchors.right: leading ? undefined : parent.right

        SymbolIcon {
            id: mark
            x: link.leading ? 0 : link.width - width
            anchors.verticalCenter: parent.verticalCenter
            size: 16
            source: Look.sym(link.symbol)
            color: link.leading ? Tokens.colors.accent : Tokens.colors.labelsSecondary
        }
        Text {
            id: word
            x: link.leading ? 24 : link.width - 24 - implicitWidth
            anchors.verticalCenter: parent.verticalCenter
            text: link.label
            color: link.leading ? Tokens.colors.accent : Tokens.colors.labelsSecondary
            font.pixelSize: Look.bodySize + 1
        }
        ActionArea {
            label: link.label
            onClicked: store.openUrl(link.url)
        }
    }

    Alert {
        id: confirmRemove
        parent: page.host.contentItem
        title: "Remove “" + (page.app.name || "") + "”?"
        message: "It will be removed from this computer. Your files stay where they are."
        buttons: ["Remove", "Cancel"]
        defaultButton: 1
        destructiveButton: 0
        onButtonClicked: (index) => { if (index === 0) store.remove(page.appKey); }
    }
}
