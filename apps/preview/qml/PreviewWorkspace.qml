pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Pdf
import WaveOS.Design
import WaveOSPreview

Item {
    id: frame
    required property var fileFacts
    required property var documentFacts
    required property PreviewNavigation navigation
    required property MarkupController markup
    required property PreviewPreferences preferences
    required property PdfDocument documentModel
    required property PdfMatches findModel
    required property PictureEditor editorModel
    function focusSearch() { toolbar.focusSearch(); }
    readonly property Item pdfView: pdfLoader.item
    readonly property Item imageView: imageLoader.item
    property alias colorPanel: adjustColor
    function openSignatures() { markupBar.openSignatures(); }
    anchors.fill: parent

    readonly property real fittedSidebar: WindowMetrics.sidebarWidth(frame.preferences.sidebarWidth, width, Look.windowMinimumWidth - Look.sidebarMinimumWidth)
    readonly property real glassRight: frame.navigation.sidebarShown ? fittedSidebar - WindowMetrics.sidebarMargin : 0
    readonly property real contentX: glassRight
    readonly property real contentRight: width - (frame.navigation.inspectorShown ? Look.inspectorWidth : 0)
    readonly property color toolbarBackground: Tokens.dark ? Look.pageBackgroundDark : Look.toolbarBackgroundLight

    WindowFrame {
        anchors.fill: parent

        // The window's own background, with a hole where the sidebar's glass is: in a
        // window in use the desktop shows through the glass, blurred, and round it is the
        // window's colour, as in every window with a sidebar.
        WindowBackground {
            anchors.fill: parent
            sidebar: sidebar
        }

        // Preview's grey, where the pages lie: from the sidebar's edge to the window's.
        Rectangle {
            x: frame.contentX
            width: parent.width - x
            height: parent.height
            color: frame.navigation.pageBackground
        }

        Item {
            id: pages
            x: frame.contentX
            width: frame.contentRight - x
            height: parent.height

            Loader {
                id: pdfLoader
                anchors.fill: parent
                active: frame.navigation.isPdf && frame.documentModel.status === PdfDocument.Ready && !frame.navigation.contactSheet
                sourceComponent: PdfView {
                    navigation: frame.navigation
                    markup: frame.markup
                    document: frame.documentModel
                    searchModel: frame.findModel
                }
                onLoaded: {
                    frame.navigation.refit();
                    item.forceActiveFocus();
                    Qt.callLater(() => frame.navigation.goToPage(frame.navigation.currentPage));
                }
            }
            Loader {
                id: sheetLoader
                anchors.fill: parent
                active: frame.navigation.isPdf && frame.documentModel.status === PdfDocument.Ready && frame.navigation.contactSheet
                sourceComponent: ContactSheet {
                    navigation: frame.navigation
                    document: frame.documentModel
                }
                onLoaded: item.forceActiveFocus()
            }
            Loader {
                id: imageLoader
                anchors.fill: parent
                active: !frame.navigation.isPdf
                sourceComponent: ImageView {
                    navigation: frame.navigation
                    markup: frame.markup
                    editor: frame.editorModel
                }
                onLoaded: item.forceActiveFocus()
            }

            Text {
                visible: frame.navigation.isPdf && frame.documentModel.status === PdfDocument.Error
                anchors.centerIn: parent
                width: parent.width - 80
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: "The file “" + frame.navigation.fileName + "” couldn’t be opened."
                font.pixelSize: WindowMetrics.body
                color: Tokens.colors.labelsSecondary
            }
        }

        // The scroll edge: what scrolls under the toolbar fades into it. Over a
        // picture it ends at the toolbar's foot, where the picture starts.
        Rectangle {
            x: frame.contentX
            width: parent.width - x
            height: frame.navigation.topRoom + (frame.navigation.isPdf ? Look.edgeFade * 0.25 : 0)
            gradient: Gradient {
                GradientStop { position: 0; color: frame.toolbarBackground }
                GradientStop { position: frame.navigation.isPdf ? 0.62 : 0.9; color: Qt.rgba(frame.toolbarBackground.r, frame.toolbarBackground.g, frame.toolbarBackground.b, frame.navigation.isPdf ? 0.86 : 1) }
                GradientStop { position: 1; color: Qt.rgba(frame.toolbarBackground.r, frame.toolbarBackground.g, frame.toolbarBackground.b, frame.navigation.isPdf ? 0 : 1) }
            }
        }

        Sidebar {
            id: sidebar
            visible: frame.navigation.sidebarShown
            width: frame.fittedSidebar
            height: parent.height
            navigation: frame.navigation
            markup: frame.markup
            document: frame.documentModel
            searchModel: frame.findModel
        }

        PreviewToolbar {
            id: toolbar
            navigation: frame.navigation
            markup: frame.markup
            width: parent.width
            contentX: frame.contentX
        }

        MarkupBar {
            id: markupBar
            visible: frame.markup.markupShown
            host: frame.markup
            x: frame.contentX
            y: Look.toolbarHeight
            width: frame.contentRight - x
        }

        FindBar {
            visible: frame.navigation.finding
            navigation: frame.navigation
            matches: frame.findModel
            x: frame.contentX
            width: Math.max(0, frame.contentRight - x)
            y: navigation.topRoom - height
        }

        AdjustColor {
            id: adjustColor
            host: frame.markup
            editor: frame.editorModel
            x: frame.contentRight - width - 12
            y: frame.navigation.topRoom + 8
        }

        WindowControls {
            x: Look.controlsX
            y: Look.controlsCentre - height / 2
        }

        InfoPanel {
            visible: frame.navigation.inspectorShown
            fileFacts: frame.fileFacts
            documentFacts: frame.documentFacts
            annotations: frame.markup.annotations
            fileUrl: frame.navigation.fileUrl
            isPdf: frame.navigation.isPdf
            x: frame.contentRight
            y: frame.navigation.topRoom
            height: parent.height - y
        }

        SidebarResizeHandle {
            visible: frame.navigation.sidebarShown
            edge: frame.glassRight
            y: Look.toolbarHeight
            currentWidth: frame.fittedSidebar
            minimum: Look.sidebarMinimumWidth
            maximum: Look.sidebarMaximumWidth
            onResizeRequested: value => frame.preferences.sidebarWidth = value
        }
    }
}
