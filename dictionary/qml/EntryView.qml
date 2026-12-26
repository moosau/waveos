pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSDictionary

// An entry: the headword in a bold serif, split into its
// syllables, with its pronunciation between bars after it; each part of speech in grey; its
// senses numbered under it in a serif, their examples in grey italics after a colon. Under
// Thesaurus the synonyms and antonyms by part of speech; under Wikipedia the article's
// summary with its picture. "All" shows each source in turn, under its name. A word in a
// definition can be clicked to look it up.
Flickable {
    id: view

    required property var host
    // all, dictionary, thesaurus or wikipedia.
    property string source: "all"
    property real textScale: 1

    readonly property var entry: host.entry
    // The colour words that can be clicked are drawn in: the text's own.
    readonly property string ink: String(inkColor)
    // An entry is in full black, as a page is, not the interface's 85 %.
    readonly property color inkColor: Tokens.dark ? Tokens.colors.graysWhite : Tokens.colors.graysBlack
    readonly property bool showsDictionary: source === "all" || source === "dictionary"
    readonly property bool showsThesaurus: (source === "all" || source === "thesaurus") && entry.thesaurus.length > 0
    readonly property bool showsWikipedia: (source === "all" || source === "wikipedia") && entry.wikipedia !== null

    contentHeight: column.height + 60
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    T.ScrollBar.vertical: ScrollBar {}

    function plain(text) {
        return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }
    function openLink(link) {
        if (link.indexOf("word:") === 0)
            host.lookUp(decodeURIComponent(link.slice(5)));
        else
            Qt.openUrlExternally(link);
    }

    Column {
        id: column
        x: Look.entrySide
        y: 22
        width: view.width - 2 * Look.entrySide
        spacing: 26

        // ---- Dictionary -----------------------------------------------------------------
        Column {
            width: parent.width
            spacing: 12
            visible: view.showsDictionary && view.entry.definitions !== null

            SourceName { text: "Dictionary"; shown: view.source === "all" }
            Text {
                width: parent.width
                textFormat: Text.RichText
                text: "<b>" + view.plain(view.entry.syllables || view.entry.word) + "</b>"
                      + (view.entry.ipa ? "&nbsp; <span style='font-size:" + Math.round(Look.pronunciationSize * view.textScale) + "px; color:" + Tokens.colors.labelsSecondary + "'>| " + view.plain(view.entry.ipa) + " |</span>" : "")
                color: view.inkColor
                font.family: Look.serif
                font.pixelSize: Look.headwordSize * view.textScale
                wrapMode: Text.Wrap
            }
            Repeater {
                model: view.entry.definitions || []
                Column {
                    id: part
                    required property var modelData
                    width: column.width
                    spacing: Look.senseSpacing
                    Text {
                        x: 2
                        // Its first sense is 2 nearer than one sense is to the next.
                        height: implicitHeight - 2
                        text: part.modelData.partOfSpeech
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Look.partOfSpeechSize * view.textScale
                    }
                    Repeater {
                        model: part.modelData.senses
                        Row {
                            id: sense
                            required property var modelData
                            required property int index
                            readonly property bool numbered: part.modelData.senses.length > 1
                            // A sense alone starts 14 in; numbers hang in the same room.
                            x: numbered ? 0 : 14
                            width: column.width - x
                            spacing: 8
                            Text {
                                width: 18
                                horizontalAlignment: Text.AlignRight
                                visible: sense.numbered
                                text: sense.index + 1
                                color: Tokens.colors.labelsSecondary
                                font.family: Look.serif
                                font.pixelSize: Look.bodySize * view.textScale
                                font.weight: Font.Bold
                            }
                            Text {
                                width: parent.width - (sense.numbered ? 26 : 0)
                                textFormat: Text.RichText
                                // With examples after it, a sense ends in their colon, not in a
                                // full stop and a colon.
                                text: (sense.modelData.examples.length > 0 ? sense.modelData.text.replace(/\.\s*$/, "") : sense.modelData.text)
                                          .replace(/LINKCOLOR/g, view.ink)
                                      + (sense.modelData.examples.length > 0
                                         ? "<font color='" + Tokens.colors.labelsSecondary + "'>: <i>" + sense.modelData.examples.join(" | ").replace(/LINKCOLOR/g, String(Tokens.colors.labelsSecondary)) + "</i></font>" : "")
                                color: view.inkColor
                                linkColor: view.inkColor
                                font.family: Look.serif
                                font.pixelSize: Look.bodySize * view.textScale
                                lineHeight: Look.bodyLine * view.textScale
                                lineHeightMode: Text.FixedHeight
                                wrapMode: Text.Wrap
                                onLinkActivated: link => view.openLink(link)
                                HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
                            }
                        }
                    }
                }
            }
            Text {
                text: "<a style='color:" + Tokens.colors.labelsTertiary + "' href='https://en.wiktionary.org/wiki/" + encodeURIComponent(view.entry.word) + "'>From Wiktionary</a>, the free dictionary (CC BY-SA)."
                textFormat: Text.RichText
                color: Tokens.colors.labelsTertiary
                linkColor: Tokens.colors.labelsTertiary
                font.pixelSize: 11
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }

        // ---- Thesaurus ------------------------------------------------------------------
        Column {
            width: parent.width
            spacing: 12
            visible: view.showsThesaurus

            SourceName { text: "Thesaurus"; shown: view.source === "all" }
            Text {
                visible: view.source === "thesaurus"
                text: "<b>" + view.plain(view.entry.word) + "</b>"
                textFormat: Text.RichText
                color: view.inkColor
                font.family: Look.serif
                font.pixelSize: Look.headwordSize * view.textScale
            }
            Repeater {
                model: view.entry.thesaurus
                Column {
                    id: group
                    required property var modelData
                    width: column.width
                    spacing: 6
                    Text {
                        x: 2
                        text: group.modelData.partOfSpeech
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: Look.partOfSpeechSize * view.textScale
                    }
                    Text {
                        x: 12
                        width: parent.width - 12
                        visible: group.modelData.synonyms.length > 0
                        textFormat: Text.RichText
                        text: group.modelData.synonyms.map(w => "<a style='text-decoration:none; color:" + view.ink + "' href='word:" + encodeURIComponent(w) + "'>" + view.plain(w) + "</a>").join(", ")
                        color: view.inkColor
                        linkColor: view.inkColor
                        font.family: Look.serif
                        font.pixelSize: Look.bodySize * view.textScale
                        wrapMode: Text.Wrap
                        onLinkActivated: link => view.openLink(link)
                    }
                    Text {
                        x: 12
                        width: parent.width - 12
                        visible: group.modelData.antonyms.length > 0
                        textFormat: Text.RichText
                        text: "<span style='font-family:sans-serif; font-size:11px; color:" + Tokens.colors.labelsSecondary + "'>ANTONYMS</span>&nbsp;&nbsp;"
                              + group.modelData.antonyms.map(w => "<a style='text-decoration:none; color:" + view.ink + "' href='word:" + encodeURIComponent(w) + "'>" + view.plain(w) + "</a>").join(", ")
                        color: view.inkColor
                        linkColor: view.inkColor
                        font.family: Look.serif
                        font.pixelSize: Look.bodySize * view.textScale
                        wrapMode: Text.Wrap
                        onLinkActivated: link => view.openLink(link)
                    }
                }
            }
        }

        // ---- Wikipedia ------------------------------------------------------------------
        Column {
            width: parent.width
            spacing: 10
            visible: view.showsWikipedia

            SourceName { text: "Wikipedia"; shown: view.source === "all" }
            Item {
                width: parent.width
                height: Math.max(wikiText.y + wikiText.height, picture.visible ? picture.height : 0)
                Image {
                    id: picture
                    anchors.right: parent.right
                    width: visible ? Math.min(180, parent.width * 0.32) : 0
                    height: visible && view.entry.wikipedia.thumbnailWidth > 0 ? width * view.entry.wikipedia.thumbnailHeight / view.entry.wikipedia.thumbnailWidth : 0
                    visible: view.showsWikipedia && view.entry.wikipedia.thumbnail !== ""
                    source: visible ? view.entry.wikipedia.thumbnail : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Text {
                    id: wikiTitle
                    width: parent.width - (picture.visible ? picture.width + 16 : 0)
                    text: view.showsWikipedia ? view.entry.wikipedia.title : ""
                    color: view.inkColor
                    font.family: Look.serif
                    font.pixelSize: Look.headwordSize * view.textScale
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                }
                Text {
                    id: wikiDescription
                    y: wikiTitle.height + 2
                    width: wikiTitle.width
                    visible: text !== ""
                    text: view.showsWikipedia ? view.entry.wikipedia.description : ""
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 13 * view.textScale
                    wrapMode: Text.Wrap
                }
                Text {
                    id: wikiText
                    y: wikiDescription.y + (wikiDescription.visible ? wikiDescription.height + 10 : 8)
                    width: wikiTitle.width
                    text: view.showsWikipedia ? view.entry.wikipedia.extract : ""
                    color: view.inkColor
                    font.family: Look.serif
                    font.pixelSize: Look.bodySize * view.textScale
                    lineHeight: Look.bodyLine * view.textScale
                    lineHeightMode: Text.FixedHeight
                    wrapMode: Text.Wrap
                }
            }
            Text {
                visible: view.showsWikipedia && view.entry.wikipedia.url !== ""
                text: "<a style='text-decoration:none; color:" + Tokens.colors.accentLabel + "' href='" + (view.showsWikipedia ? view.entry.wikipedia.url : "") + "'>Read More on Wikipedia</a>"
                textFormat: Text.RichText
                color: Tokens.colors.accentLabel
                linkColor: Tokens.colors.accentLabel
                font.pixelSize: 13
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }

        // ---- Nothing ----------------------------------------------------------------------
        Column {
            width: parent.width
            spacing: 10
            visible: !view.host.loading && ((view.source === "dictionary" && view.entry.definitions === null)
                     || (view.source === "thesaurus" && view.entry.thesaurus.length === 0)
                     || (view.source === "wikipedia" && view.entry.wikipedia === null)
                     || (view.source === "all" && view.entry.definitions === null && view.entry.wikipedia === null))
            Text {
                width: parent.width
                text: view.host.offline ? "Dictionary Isn’t Available Offline" : "No Entries Found"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 20
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width
                text: view.host.offline
                      ? "Definitions come from Wiktionary and Wikipedia, which need the internet. This computer has no dictionary of its own."
                      : view.host.nearest.length > 0 ? "Did you mean:" : "Nothing was found for “" + view.entry.word + "”."
                color: Tokens.colors.labelsSecondary
                font.pixelSize: 13
                wrapMode: Text.Wrap
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: view.host.offline ? [] : view.host.nearest
                    PushButton {
                        required property string modelData
                        text: modelData
                        onClicked: view.host.lookUp(modelData)
                    }
                }
            }
        }
    }

    component SourceName: Text {
        property bool shown: true
        visible: shown
        color: Tokens.colors.labelsTertiary
        font.pixelSize: 11
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.5
    }
}
