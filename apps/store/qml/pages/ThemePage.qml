pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Create, Work, Develop and Play, as WaveOS's Store has them: Create, Work and
// Develop open with two cards, each a line in capitals, a headline and a screenshot; Play
// with a large card and two screenshots; then lists of apps, each under its name with See
// All. What is on them is WaveOS's picks (Picks.create, .work, .develop, .play).
Page {
    id: page

    required property string theme
    readonly property var picks: Picks[theme]

    title: picks.title
    loaded: store.ready

    function first(packages) {
        return store.ready ? packages.map(p => store.apps([p])[0] || ({})) : packages.map(p => ({}));
    }

    // Create, Work, Develop: the two cards.
    Row {
        visible: !!page.picks.features
        spacing: Look.columnGap

        Repeater {
            model: page.picks.features || []

            FeatureCard {
                required property var modelData
                required property int index
                width: (page.bodyWidth - Look.columnGap) / 2
                app: page.first(page.picks.features.map(f => f.package))[index]
                eyebrow: modelData.eyebrow
                title: modelData.title
                onChosen: (key) => page.host.openApp(key)
            }
        }
    }

    // Play: the large card and the two screenshots under it.
    Column {
        visible: !!page.picks.hero
        width: page.bodyWidth

        Item { width: 1; height: Look.heroTop }
        HeroCard {
            width: parent.width
            height: Look.playHeroHeight
            app: page.picks.hero ? page.first([page.picks.hero.package])[0] : ({})
            eyebrow: page.picks.hero ? page.picks.hero.eyebrow : ""
            title: page.picks.hero ? page.picks.hero.title : ""
            onChosen: (key) => page.host.openApp(key)
        }
        Item { width: 1; height: Look.playGap }
        Row {
            spacing: Look.columnGap

            Repeater {
                model: page.picks.pictures ? page.first(page.picks.pictures) : []

                Shot {
                    required property var modelData
                    width: (page.bodyWidth - Look.columnGap) / 2
                    height: Look.playPictureHeight
                    radius: Look.cardRadius
                    source: modelData.screenshot || ""
                    icon: modelData.icon || ""

                    ActionArea {
                        label: parent.modelData.name || "Open App"
                        onClicked: page.host.openApp(parent.modelData.key)
                    }
                }
            }
        }
    }

    Repeater {
        model: page.picks.sections

        Column {
            id: lists
            required property var modelData
            readonly property var apps: !store.ready ? []
                : modelData.packages ? store.apps(modelData.packages)
                : store.inCategories(modelData.categories, modelData.limit || 8,
                                     store.apps(modelData.skip || []).map(a => a.key))
            width: page.bodyWidth
            topPadding: Look.afterPictures

            Section {
                width: parent.width
                title: lists.modelData.title
                link: lists.modelData.categories ? "See All" : ""
                onLinkClicked: page.host.openList(lists.modelData.title, { categories: lists.modelData.categories })
            }
            AppGrid {
                width: parent.width
                large: !!lists.modelData.large
                apps: lists.apps
                onChosen: (key) => page.host.openApp(key)
            }
        }
    }
}
