pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A segmented control: the kit's Segmented Control, two to eight equal segments on one
// push button's backing, with separators between those that are not chosen. The chosen
// one is filled with the accent (grey in a window that is not in use). Each segment's
// look (on or off; idle, held, disabled; in the window in use or another) is the kit's
// _Segment variant, from Tokens.segmentLooks; the backing and separators come from
// Tokens.segmentedControl.
//
// `model` is the segments' labels. A segment can instead be an object: `text`, with
// `bold`, `italic` or `underline` to set its label so (a text editor's B, I and U), or
// `symbol`, an image drawn in the label's colour in place of a label (SymbolIcon). One is
// chosen at a time (`currentIndex`, -1 for none,
// as the kit's "Selected = None"), or with `multiSelection` any number (`selection`, a
// list of indexes), each drawn as the kit draws a chosen one. With `toolbar` set it is
// the kit's Window/Segmented Control, on the toolbar's glass (Tokens.toolbarSegmentLooks), 36
// high for Large and XL as ToolbarButton is, with WaveOS's hairlines between segments.
T.Control {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    property bool toolbar: false
    property var model: []
    property int currentIndex: -1
    property bool multiSelection: false
    property var selection: []
    // A segment shown held, for the gallery; -1 for none.
    property int pressedIndex: -1
    // The side of a segment's symbol, for segments given one.
    property real symbolSize: Math.round(metrics.globalFontSize * 1.25)

    // A segment was chosen (or, with multiSelection, turned on or off) by the user.
    signal activated(int index)

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var toolbarSize: Tokens.toolbarSegmentSizes[controlSize >= Design.Large ? "xl" : "medium"]
    readonly property var hairline: Tokens.windowLooks.buttonGroups[controlSize >= Design.Large ? "xl" : "medium"]
    readonly property int count: model.length !== undefined ? model.length : model
    readonly property var base: Tokens.segmentedControl
    // Measured: the backing is black, or white
    // in Dark, at 7.6%, disabled too (the kit has 5%); a chosen segment in a window not in use
    // (where the accent goes grey) lays 12.3% more over it; the separators are the same grey
    // at 9.7% over the backing (the kit's are an opaque grey, darker than the backing in Dark);
    // the labels are in the plain label colours, labelColor (85%) and, disabled,
    // tertiaryLabelColor (25%), not the kit's vibrant greys.
    readonly property real fillOpacity: Tokens.dark ? 0.085 : 0.055
    readonly property real chosenOpacity: Tokens.dark ? 0.13 : 0.09
    readonly property real separatorOpacity: Tokens.dark ? 0.13 : 0.10
    readonly property var plainColor: ({ "glyphsNeutralIdle": "labelsPrimary", "glyphsNeutralDisabled": "labelsTertiary",
                                         "labelsVibrantPrimary": "labelsPrimary", "labelsVibrantTertiary": "labelsTertiary" })

    function isOn(index) {
        return multiSelection ? selection.indexOf(index) >= 0 : index === currentIndex;
    }

    focusPolicy: Qt.TabFocus
    implicitWidth: Math.max(implicitBackgroundWidth, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: toolbar ? toolbarSize.height : metrics.globalHeight
    padding: toolbar ? toolbarSize.padding : 0

    // In the toolbar the kit's segments hold symbols; a label is set as the toolbar's
    // pop-up button sets its own.
    readonly property var toolbarLabel: Tokens.toolbarButtonSizes["popUp." + (controlSize >= Design.Large ? "xl" : "medium")]
    font.weight: toolbar ? toolbarLabel.labelWeight : Tokens.controlLabel.weight
    font.pixelSize: toolbar ? toolbarLabel.labelSize : metrics.globalFontSize

    Keys.onLeftPressed: if (!multiSelection && currentIndex > 0) { currentIndex--; activated(currentIndex); }
    Keys.onRightPressed: if (!multiSelection && currentIndex < count - 1) { currentIndex++; activated(currentIndex); }

    FontMetrics {
        id: metricsOfFont

        font: control.font
    }

    // As wide as the widest label needs, every segment as wide as that one: the kit's
    // segments are equal, their labels between its Segmented Control margins (in the
    // toolbar, between the kit's fixed button widths at least).
    readonly property real segmentImplicitWidth: {
        let widest = 0;
        for (let i = 0; i < count; ++i) {
            const m = model[i];
            widest = Math.max(widest, m && m.symbol ? symbolSize
                                    : metricsOfFont.advanceWidth(typeof m === "string" ? m : (m && m.text) || ""));
        }
        return toolbar ? Math.max(toolbarSize.buttonWidth, Math.ceil(widest) + 2 * 7)
                       : Math.ceil(widest) + 2 * metrics.segmentedControlMargins;
    }

    contentItem: Item {
        implicitWidth: control.count * control.segmentImplicitWidth
                       + (control.count - 1) * (control.toolbar ? control.toolbarSize.spacer : -control.base.overlap)
        implicitHeight: control.toolbar ? control.toolbarSize.buttonHeight : control.metrics.globalHeight

        Row {
            id: row

            // The segments share the width equally; in the content area they overlap by the
            // kit's one point, which the separators sit in.
            readonly property real segmentWidth: control.count > 0
                ? (control.availableWidth + (control.toolbar ? -(control.count - 1) * control.toolbarSize.spacer
                                                              : (control.count - 1) * control.base.overlap)) / control.count
                : 0

            anchors.fill: parent
            spacing: control.toolbar ? control.toolbarSize.spacer : -control.base.overlap
            layoutDirection: control.mirrored ? Qt.RightToLeft : Qt.LeftToRight

            Repeater {
                model: control.model

                T.AbstractButton {
                    id: segment

                    required property int index
                    required property var modelData

                    readonly property var entry: typeof modelData === "string" ? ({ text: modelData }) : (modelData || ({}))
                    readonly property bool on: control.isOn(index)
                    readonly property bool held: down || control.pressedIndex === index
                    readonly property var look: control.toolbar
                        ? Tokens.toolbarSegmentLooks[!control.enabled ? "disabled" : on ? "selected" : "idle"]
                        : Tokens.segmentLooks[[on ? "on" : "off", !control.enabled ? "disabled" : held ? "clicked" : "idle",
                                               control.windowActive ? "active" : "inactive"].join(".")]

                    width: row.segmentWidth
                    height: control.availableHeight
                    text: typeof modelData === "string" ? modelData : (modelData.text ?? "")
                    focusPolicy: Qt.NoFocus

                    onClicked: {
                        if (control.multiSelection) {
                            const s = control.selection.slice();
                            const at = s.indexOf(index);
                            if (at >= 0)
                                s.splice(at, 1);
                            else
                                s.push(index);
                            control.selection = s;
                        } else {
                            control.currentIndex = index;
                        }
                        control.activated(index);
                    }

                    background: Item {
                        Bezel {
                            visible: !control.toolbar
                            anchors.fill: parent
                            radius: control.metrics.buttonRadius
                            layers: control.toolbar ? [] : segment.look.bezel
                            fillOpacity: segment.on && !segment.held && !control.windowActive ? control.chosenOpacity : -1
                            opacity: control.toolbar ? 0 : segment.look.bezelOpacity
                            colors: control.colors
                        }
                        Rectangle {
                            visible: control.toolbar && segment.look.fill !== ""
                            anchors.fill: parent
                            radius: height / 2
                            color: control.toolbar && segment.look.fill ? control.colors[segment.look.fill] : "transparent"
                            opacity: control.toolbar ? segment.look.fillOpacity : 0
                        }
                    }

                    contentItem: Item {
                        implicitWidth: segment.entry.symbol ? control.symbolSize : label.implicitWidth
                        implicitHeight: label.implicitHeight

                        Text {
                            id: label

                            anchors.fill: parent
                            visible: !segment.entry.symbol
                            text: segment.text
                            font.family: control.font.family
                            font.pixelSize: control.font.pixelSize
                            font.weight: segment.entry.bold ? Font.Bold : control.font.weight
                            font.italic: !!segment.entry.italic
                            font.underline: !!segment.entry.underline
                            color: control.colors[control.toolbar ? segment.look.label
                                                                  : control.plainColor[segment.look.label] ?? segment.look.label]
                            opacity: segment.look.labelOpacity
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        SymbolIcon {
                            anchors.centerIn: parent
                            visible: !!segment.entry.symbol
                            size: control.symbolSize
                            source: segment.entry.symbol || ""
                            color: control.colors[control.toolbar ? segment.look.label
                                                                  : control.plainColor[segment.look.label] ?? segment.look.label]
                            opacity: segment.look.labelOpacity
                        }
                    }
                }
            }
        }
    }

    background: Item {
        implicitHeight: control.toolbar ? control.toolbarSize.height : control.metrics.globalHeight

        Bezel {
            visible: !control.toolbar
            anchors.fill: parent
            radius: control.metrics.buttonRadius
            layers: control.base.bezel
            fillOpacity: control.fillOpacity
            opacity: control.base.bezelOpacity
            colors: control.colors
        }

        ControlGlass {
            visible: control.toolbar
            anchors.fill: parent
            dark: control.dark
        }

        // The separators: in the overlap between two segments, unless either is chosen
        // or held (the kit leaves them out beside a filled segment). In the toolbar they are
        // a ToolbarGroup's hairlines, in the middle of the room between two segments.
        Repeater {
            model: Math.max(0, control.count - 1)

            Rectangle {
                required property int index

                readonly property bool hidden: control.isOn(index) || control.isOn(index + 1)
                                               || control.pressedIndex === index || control.pressedIndex === index + 1

                visible: !hidden
                x: {
                    // The room between two segments: the toolbar's spacer, or less than none.
                    const room = control.toolbar ? control.toolbarSize.spacer : -control.base.overlap;
                    const at = control.leftPadding + (index + 1) * (row.segmentWidth + room) - (room + width) / 2;
                    return control.mirrored ? control.width - at - width : at;
                }
                y: (control.height - height) / 2
                width: control.toolbar ? control.hairline.dividerWidth : control.base.separatorWidth
                height: control.toolbar ? control.hairline.dividerHeight : control.metrics.segmentedControlHeightSeparator
                color: control.colors.controlFill
                opacity: control.toolbar ? control.hairline.divider[1] : control.separatorOpacity
            }
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: control.toolbar ? height / 2 : control.metrics.buttonRadius
            color: control.colors.accent
        }
    }
}
