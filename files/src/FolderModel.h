#pragma once

#include <KFileItem>

#include <QAbstractListModel>
#include <QHash>
#include <QPointer>
#include <QSet>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

class KCoreDirLister;

// What is in one folder, for a view to show: the items KIO lists there (any folder KIO
// can list, so the trash, network shares, disks and search results too), sorted and
// filtered as Files does, with which of them are selected. In the list view a folder
// can be opened in place (its items follow it, set in by one level).
//
// Files's own places are named as Files names them: recents:/ is what was opened
// lately (KIO's recentlyused:/files), applications:/ every app, as a folder of apps.
class FolderModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    // The folder, as a URL (file:///home/a/Documents, trash:/, recents:/).
    Q_PROPERTY(QString url READ url WRITE setUrl NOTIFY urlChanged)
    // What the folder is called: "Documents", "Recents", "Trash".
    Q_PROPERTY(QString title READ title NOTIFY urlChanged)
    // The icon of the folder (folder-documents, user-trash).
    Q_PROPERTY(QString iconName READ iconName NOTIFY iconNameChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY showHiddenChanged)
    // 0 name, 1 date modified, 2 size, 3 kind, 4 date added (Recents: when opened).
    Q_PROPERTY(int sortColumn READ sortColumn WRITE setSortColumn NOTIFY sortChanged)
    Q_PROPERTY(int sortOrder READ sortOrder WRITE setSortOrder NOTIFY sortChanged)
    Q_PROPERTY(bool foldersFirst READ foldersFirst WRITE setFoldersFirst NOTIFY sortChanged)
    // Only the items whose names have this in them.
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(int selectionCount READ selectionCount NOTIFY selectionChanged)
    // The row the keys move from, and the one Shift extends the selection from.
    Q_PROPERTY(int currentRow READ currentRow WRITE setCurrentRow NOTIFY currentRowChanged)
    Q_PROPERTY(bool isTrash READ isTrash NOTIFY urlChanged)
    // A folder of its own (not recents, search results or apps): things can be made and
    // put in it.
    Q_PROPERTY(bool isVirtual READ isVirtual NOTIFY urlChanged)
    Q_PROPERTY(bool writable READ writable NOTIFY writableChanged)
    // Why the folder could not be listed, if it could not.
    Q_PROPERTY(QString errorText READ errorText NOTIFY errorTextChanged)
    // Free room on the folder's disk, in bytes; -1 if not known.
    Q_PROPERTY(qint64 freeSpace READ freeSpace NOTIFY freeSpaceChanged)
    // View > Use Groups: the items in groups, one after another, each sorted in itself as
    // the folder is. 0 none, 1 kind ("Folders", "Images", "PDF Documents"), 2 date last
    // opened, 3 date modified, 4 date created (each "Today", "Yesterday", "Previous 7 Days",
    // "Previous 30 Days", then the months of this year and the years before, newest
    // first).
    Q_PROPERTY(int groupBy READ groupBy WRITE setGroupBy NOTIFY groupByChanged)
    // The groups, in order: [{title, first, count}], the rows of each from `first`; empty
    // when not grouped.
    Q_PROPERTY(QVariantList groups READ groups NOTIFY groupsChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        UrlRole,
        IconNameRole,
        IsDirRole,
        SizeTextRole,
        ModifiedTextRole,
        KindRole,
        LevelRole,
        ExpandedRole,
        SelectedRole,
        HiddenRole,
        ThumbnailRole,
        MimeTypeRole,
        IsLinkRole,
        LocalPathRole,
        CanThumbnailRole,
        ExpandingRole,
        // The group's name, which of the groups it is, and where in it the row is.
        SectionRole,
        GroupIndexRole,
        GroupRowRole,
    };
    Q_ENUM(Roles)

    explicit FolderModel(QObject *parent = nullptr);
    ~FolderModel() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString url() const;
    void setUrl(const QString &url);
    QString title() const;
    QString iconName() const;
    bool loading() const;
    int count() const;
    bool showHidden() const;
    void setShowHidden(bool show);
    int sortColumn() const;
    void setSortColumn(int column);
    int sortOrder() const;
    void setSortOrder(int order);
    bool foldersFirst() const;
    void setFoldersFirst(bool first);
    QString filter() const;
    void setFilter(const QString &filter);
    int selectionCount() const;
    int currentRow() const;
    void setCurrentRow(int row);
    bool isTrash() const;
    bool isVirtual() const;
    bool writable() const;
    QString errorText() const;
    qint64 freeSpace() const;
    int groupBy() const;
    void setGroupBy(int groupBy);
    QVariantList groups() const;

    // Selecting: mode 0 the row alone, 1 the row toggled (Ctrl), 2 everything from the
    // current row to it (Shift), 3 the row added.
    Q_INVOKABLE void select(int row, int mode = 0);
    Q_INVOKABLE void selectRows(const QVariantList &rows, bool add);
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE bool isSelected(int row) const;
    // The selected items, as URLs to act on (an item in Recents or a search is the file
    // itself, not its place in the listing), in the order shown.
    Q_INVOKABLE QStringList selectedUrls() const;
    // Selects these, once they are listed (a folder just made, files just pasted).
    Q_INVOKABLE void selectUrls(const QStringList &urls);
    Q_INVOKABLE int rowForUrl(const QString &url) const;
    Q_INVOKABLE QString urlAt(int row) const;
    Q_INVOKABLE bool isDirAt(int row) const;
    // Everything known about the item in `row`, for Get Info.
    Q_INVOKABLE QVariantMap itemAt(int row) const;
    // A folder opened in place in the list (its disclosure triangle).
    Q_INVOKABLE void setExpanded(int row, bool expanded);
    // Type to select: the first row from `from` whose name starts with `prefix`.
    Q_INVOKABLE int findPrefix(const QString &prefix, int from = 0) const;
    Q_INVOKABLE void reload();
    // Asks for a picture of the file's content in place of its icon.
    Q_INVOKABLE void requestThumbnail(int row);

Q_SIGNALS:
    void urlChanged();
    void iconNameChanged();
    void loadingChanged();
    void countChanged();
    void showHiddenChanged();
    void sortChanged();
    void filterChanged();
    void selectionChanged();
    void currentRowChanged();
    void writableChanged();
    void errorTextChanged();
    void freeSpaceChanged();
    void groupByChanged();
    void groupsChanged();
    // The folder moved (a redirection, or it was renamed): the window follows it.
    void redirected(const QString &url);
    // The selection asked for with selectUrls() is now in place: the view shows it.
    void selectionRestored(int row);

private:
    struct Entry {
        KFileItem item;
        int level = 0;
        int group = -1;
        int groupRow = 0;
    };
    // Where an item goes among the groups: groups are in the order of `rank`, then of
    // their names; "Other" comes last.
    struct GroupKey {
        int rank = 0;
        QString title;
    };
    GroupKey groupOf(const KFileItem &item) const;
    static bool groupBefore(const GroupKey &a, const GroupKey &b);

    void openListing();
    void addItems(const QUrl &dir, const KFileItemList &items);
    void removeItems(const KFileItemList &items);
    void refreshItems(const QList<QPair<KFileItem, KFileItem>> &items);
    // Works out the rows again from what is listed, and tells the views only what changed.
    void rebuild();
    void scheduleRebuild();
    void listApplications();
    void updateFreeSpace();
    void setLoading(bool loading);
    bool lessThan(const KFileItem &a, const KFileItem &b) const;
    QUrl actionUrl(const KFileItem &item) const;
    QString kindOf(const KFileItem &item) const;
    QString thumbnailFor(const KFileItem &item) const;
    void applyPendingSelection();

    KCoreDirLister *m_lister = nullptr;
    QString m_url;
    QUrl m_listedUrl;
    QHash<QUrl, KFileItemList> m_dirs;
    QSet<QUrl> m_expanded;
    QSet<QUrl> m_expanding;
    QList<Entry> m_rows;
    QHash<QUrl, int> m_rowOf;
    QSet<QUrl> m_selected;
    QSet<QUrl> m_pendingSelection;
    QUrl m_current;
    QUrl m_anchor;
    bool m_loading = false;
    bool m_showHidden = false;
    int m_sortColumn = 0;
    int m_sortOrder = Qt::AscendingOrder;
    bool m_foldersFirst = false;
    QString m_filter;
    QString m_errorText;
    qint64 m_freeSpace = -1;
    bool m_rebuildScheduled = false;
    bool m_writable = false;
    KFileItem m_rootItem;
    int m_groupBy = 0;
    QStringList m_groupTitles;
    QVariantList m_groups;
};
