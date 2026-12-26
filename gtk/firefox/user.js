// WaveOS: Firefox as Browser. Written into each Firefox profile's user.js by gtk/apply.sh,
// between these two marks; whatever else the file has is the account's own and stays. Read
// at every start, so these hold even if changed in Firefox's settings.
// Reads chrome/userChrome.css and chrome/userContent.css (the toolbar, the tabs and the
// start page).
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
// The tabs in the window's top, its buttons drawn by Firefox (userChrome.css), and in a row
// across the window, not down its side.
user_pref("browser.tabs.inTitlebar", 1);
user_pref("sidebar.verticalTabs", false);
// Browser's Start Page: Favorites, two rows of them, and nothing sponsored, no stories, no
// search box and no weather.
user_pref("browser.newtabpage.activity-stream.feeds.topsites", true);
user_pref("browser.newtabpage.activity-stream.topSitesRows", 2);
user_pref("browser.newtabpage.activity-stream.showSponsored", false);
user_pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);
user_pref("browser.newtabpage.activity-stream.feeds.section.topstories", false);
user_pref("browser.newtabpage.activity-stream.feeds.section.highlights", false);
user_pref("browser.newtabpage.activity-stream.showSearch", false);
user_pref("browser.newtabpage.activity-stream.showWeather", false);
user_pref("browser.newtabpage.activity-stream.system.showWeather", false);
// Browser opens on its Start Page, not on a welcome to Firefox, its notice about the data it
// sends, or what is new in a version.
user_pref("browser.aboutwelcome.enabled", false);
user_pref("trailhead.firstrun.didSeeAboutWelcome", true);
user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("startup.homepage_welcome_url", "");
user_pref("startup.homepage_welcome_url.additional", "");
user_pref("browser.startup.firstrunSkipsHomepage", true);
// Browser shows no bookmarks bar until it is asked for (View > Show Favorites Bar).
user_pref("browser.toolbars.bookmarks.visibility", "never");
// Its menus (File, Edit, View, History) in the menu bar, as every app's are.
user_pref("widget.gtk.global-menu.enabled", true);
user_pref("widget.gtk.global-menu.wayland.enabled", true);
// The toolbar's own symbols (chrome/waveos-browser) are drawn in the toolbar's colours.
user_pref("svg.context-properties.content.enabled", true);
// The start page that userContent.css lays out: Firefox 160 brought another in its place.
user_pref("browser.newtabpage.activity-stream.nova.enabled", false);
// The address without its https://, no picker of search engines before it, and the
// extensions' button only once there is one.
user_pref("browser.urlbar.trimHttps", true);
user_pref("browser.urlbar.scotchBonnet.enableOverride", false);
user_pref("extensions.unifiedExtensions.button.always_visible", false);
// Share, which browser.css lays in the toolbar beside New Tab: Copy Link, Send Email, a picture
// of the page and its address as a QR code, drawn by Firefox itself and without its mark.
user_pref("browser.urlbar.share-button.enabled", true);
user_pref("browser.shareqrcode.embed_logo", false);
// The tab overview's button is there whatever the number of tabs.
user_pref("browser.tabs.tabmanager.enabled", true);
// Nothing of Firefox's own offers: its AI, its accounts, Pocket and tips in the address field.
user_pref("browser.ml.chat.enabled", false);
user_pref("browser.ml.enable", false);
user_pref("identity.fxaccounts.toolbar.enabled", false);
user_pref("browser.urlbar.suggest.quicksuggest.sponsored", false);
user_pref("browser.urlbar.suggest.quicksuggest.nonsponsored", false);
user_pref("browser.vpn_promo.enabled", false);
user_pref("browser.newtabpage.activity-stream.asrouter.userprefs.cfr.addons", false);
user_pref("browser.newtabpage.activity-stream.asrouter.userprefs.cfr.features", false);
// The Favorites a new account starts with, as Browser's does; the sites visited most, and
// those pinned, take their places.
user_pref("browser.newtabpage.activity-stream.default.sites", "https://www.google.com/,https://www.wikipedia.org/,https://www.youtube.com/,https://www.yahoo.com/,https://www.github.com/,https://www.linkedin.com/");
user_pref("browser.topsites.useRemoteSetting", false);
// Quitting quits, and closing a window closes it, with no question about its tabs.
user_pref("browser.tabs.warnOnClose", false);
user_pref("browser.warnOnQuitShortcut", false);
user_pref("browser.warnOnQuit", false);
// No tip about opening the tabs of last time (History has them).
user_pref("browser.startup.couldRestoreSession.count", -1);
// The window's corners: 26, as Browser's, whose window has a toolbar; the GTK theme's 16 are
// for windows with a title bar alone. The lower ones too.
user_pref("ui.titlebarRadius", 26);
user_pref("widget.gtk.rounded-bottom-corners.enabled", true);
