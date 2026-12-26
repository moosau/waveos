pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSStore

// Discover, as WaveOS's Store shows it: a large card, two smaller cards under it, and then
// lists of apps, each under its name with See All. What is on it is WaveOS's picks
// (Picks.discover), with each app's own screenshots and summary.
Page {
    id: page

    title: "Discover"
    loaded: store.ready

    readonly property var picks: Picks.discover
    readonly property var hero: store.ready ? (store.apps([picks.hero.package])[0] || ({})) : ({})
    readonly property var stories: store.ready ? picks.stories.map(s => store.apps([s.package])[0] || ({})) : [{}, {}]

    Item { width: 1; height: Look.heroTop }

    HeroCard {
        width: parent.width
        height: Look.heroHeight
        app: page.hero
        eyebrow: page.picks.hero.eyebrow
        title: page.picks.hero.title
        onChosen: (key) => page.host.openApp(key)
    }

    Item { width: 1; height: Look.storyGap }

    Row {
        spacing: Look.columnGap

        Repeater {
            model: page.picks.stories

            StoryCard {
                required property var modelData
                required property int index
                width: (page.bodyWidth - Look.columnGap) / 2
                app: page.stories[index] || ({})
                eyebrow: modelData.eyebrow
                title: modelData.title
                onChosen: (key) => page.host.openApp(key)
            }
        }
    }

    Repeater {
        model: page.picks.sections

        Lists {
            required property var modelData
            width: page.bodyWidth
            section: modelData
            host: page.host
        }
    }

    // A list of the page's: its section's start, and its apps in two columns.
    component Lists: Column {
        id: lists
        required property var section
        required property var host
        readonly property var apps: !store.ready ? []
            : section.packages ? store.apps(section.packages)
            : store.inCategories(section.categories, section.limit || 8,
                                 store.apps(section.skip || []).map(a => a.key))

        topPadding: Look.afterPictures

        Section {
            width: parent.width
            title: lists.section.title
            link: lists.section.categories ? "See All" : ""
            onLinkClicked: lists.host.openList(lists.section.title, { categories: lists.section.categories })
        }
        AppGrid {
            width: parent.width
            apps: lists.apps
            onChosen: (key) => lists.host.openApp(key)
        }
    }
}
