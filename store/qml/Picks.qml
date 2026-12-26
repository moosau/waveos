pragma Singleton
import QtQuick

// What the Store's own pages show: WaveOS's picks of apps from Ubuntu's catalogue, each
// by the name of its package, under WaveOS's own headings, laid out as WaveOS's Store
// lays out its pages. The apps are what this computer can install,
// the words are WaveOS's, and the pictures are each app's own screenshots. A pick the
// catalogue does not have is left out of its page.
QtObject {
    // The sidebar's pages, in its order.
    readonly property var pages: [
        { id: "discover", title: "Discover", symbol: "store-discover" },
        { id: "create", title: "Create", symbol: "store-create" },
        { id: "work", title: "Work", symbol: "store-work" },
        { id: "play", title: "Play", symbol: "store-play" },
        { id: "develop", title: "Develop", symbol: "store-develop" },
        { id: "categories", title: "Categories", symbol: "store-categories" },
        { id: "updates", title: "Updates", symbol: "store-updates" },
    ]

    // Discover: one large card, two smaller ones, and lists.
    readonly property var discover: ({
        hero: { package: "krita", eyebrow: "WaveOS Picks", title: "Paint like you mean it" },
        stories: [
            { package: "darktable", eyebrow: "Apps We Love", title: "Develop your photos" },
            { package: "kdenlive", eyebrow: "Get Started", title: "Cut your first film" },
        ],
        sections: [
            { title: "Essentials for Every Computer", packages: ["vlc", "libreoffice-writer", "remmina", "qbittorrent", "foliate", "handbrake", "kontact", "filezilla"] },
            { title: "Great Apps for Creative Work", categories: ["Graphics", "AudioVideoEditing"], limit: 8 },
            { title: "Games to Unwind With", categories: ["Game"], limit: 8 },
        ]
    })

    // Create, Work and Develop: two cards with a picture each, then lists. Play: a large
    // card and two pictures, then lists.
    readonly property var create: ({
        title: "Create",
        features: [
            { package: "gimp", eyebrow: "Apps We Love", title: "Edit pictures layer by layer" },
            { package: "inkscape", eyebrow: "Get Started", title: "Draw in shapes and lines" },
        ],
        sections: [
            { title: "Great Apps for Pictures", categories: ["Graphics", "Photography"], limit: 8, skip: ["gimp", "inkscape"] },
            { title: "Make Videos and Music", categories: ["AudioVideoEditing", "Audio"], limit: 8 },
        ]
    })
    readonly property var work: ({
        title: "Work",
        features: [
            { package: "libreoffice-writer", eyebrow: "Productivity", title: "Write, count and present" },
            { package: "evolution", eyebrow: "Stay on Top", title: "Your mail and diary together" },
        ],
        sections: [
            { title: "Get Things Done", categories: ["Office"], limit: 8, skip: ["libreoffice-writer", "evolution"] },
            { title: "Keep Your Money in Order", categories: ["Finance"], limit: 6 },
        ]
    })
    readonly property var develop: ({
        title: "Develop",
        features: [
            { package: "gnome-builder", eyebrow: "Get Started", title: "Build apps for the desktop" },
            { package: "qtcreator", eyebrow: "For Qt Developers", title: "Design and code in one place" },
        ],
        sections: [
            { title: "Essential Apps for Developers", categories: ["Development"], limit: 10, skip: ["gnome-builder", "qtcreator"], large: true },
        ]
    })
    readonly property var play: ({
        title: "Play",
        hero: { package: "0ad", eyebrow: "Our Favourites", title: "Build an empire through the ages" },
        pictures: ["supertuxkart", "endless-sky"],
        sections: [
            { title: "Games for Everyone", categories: ["Game"], limit: 8, skip: ["0ad", "supertuxkart", "endless-sky"] },
            { title: "Quick Games for a Break", categories: ["CardGame", "BoardGame", "LogicGame"], limit: 6 },
        ]
    })

    // The Categories page: the desktop standard's categories, gathered under WaveOS's
    // names, in alphabetical order; each with a coloured symbol of WaveOS's
    // own (symbols/category-*.svg), filled as WaveOS's are.
    readonly property var categories: [
        { title: "Accessibility", symbol: "category-accessibility", categories: ["Accessibility"] },
        { title: "Audio & Music", symbol: "category-music", categories: ["Audio", "Music"] },
        { title: "Developer Tools", symbol: "category-developer", categories: ["Development"] },
        { title: "Education", symbol: "category-education", categories: ["Education"] },
        { title: "Finance", symbol: "category-finance", categories: ["Finance"] },
        { title: "Games", symbol: "category-games", categories: ["Game"] },
        { title: "Graphics & Design", symbol: "category-graphics", categories: ["Graphics"] },
        { title: "Health & Medicine", symbol: "category-health", categories: ["MedicalSoftware"] },
        { title: "Internet", symbol: "category-internet", categories: ["Network", "WebBrowser"] },
        { title: "Office", symbol: "category-office", categories: ["Office"] },
        { title: "Photography", symbol: "category-photo", categories: ["Photography"] },
        { title: "Reference", symbol: "category-reference", categories: ["Dictionary", "Documentation", "Literature"] },
        { title: "Science", symbol: "category-science", categories: ["Science", "Math", "Astronomy", "Chemistry"] },
        { title: "Social Networking", symbol: "category-social", categories: ["Chat", "InstantMessaging", "Email", "IRCClient"] },
        { title: "System", symbol: "category-system", categories: ["System", "Monitor"] },
        { title: "Utilities", symbol: "category-utilities", categories: ["Utility"] },
        { title: "Video", symbol: "category-video", categories: ["Video", "Player", "TV"] },
        { title: "Writing", symbol: "category-writing", categories: ["TextEditor", "WordProcessor"] },
    ]
    // Under the categories: a short list of WaveOS's essentials.
    readonly property var essentials: ({ title: "WaveOS Essentials", packages: ["gimp", "vlc", "libreoffice-writer", "kdenlive", "inkscape", "darktable", "remmina", "foliate"] })
}
