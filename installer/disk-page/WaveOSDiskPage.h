/* The installer's step that chooses the disk, dressed as its other steps are: the wallpaper
 * out of focus, one panel in the middle, a title, the disks as pictures to pick from, and
 * under them what to do with the one picked, in plain words. A part of WaveOS, put into
 * Calamares' partition module by disk-page.patch; what the choices do is Calamares' own code,
 * unchanged. Colours and sizes are those of ../branding/Look.qml.
 *
 *   SPDX-License-Identifier: GPL-3.0-or-later
 */
#pragma once

#include "Branding.h"

#include <QApplication>
#include <QComboBox>
#include <QItemSelectionModel>
#include <QListView>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QScreen>
#include <QStyledItemDelegate>
#include <QSvgRenderer>
#include <QWidget>

namespace WaveOSDiskPage
{
constexpr int panelWidth = 780;
constexpr int panelHeight = 600;
constexpr int panelRadius = 26;
constexpr int padding = 44;
// The title and the line under it, and the room to what follows.
constexpr int headHeight = 104;

inline QRect panel( const QWidget* page )
{
    const int w = qMin( panelWidth, page->width() - 40 );
    const int h = qMin( panelHeight, page->height() - 40 );
    return QRect( ( page->width() - w ) / 2, ( page->height() - h ) / 2, w, h );
}

// The room the page's own things have in it.
inline QMargins margins( const QWidget* page )
{
    const QRect p = panel( page );
    return QMargins( p.left() + padding, p.top() + padding + headHeight,
                     page->width() - p.right() - 1 + padding, page->height() - p.bottom() - 1 + 28 );
}

inline void paint( QWidget* page )
{
    QPainter painter( page );
    painter.setRenderHints( QPainter::Antialiasing | QPainter::SmoothPixmapTransform );
    // The wallpaper, covering the screen, of which this is a part (Backdrop.qml).
    static const QPixmap backdrop( Calamares::Branding::instance()->componentDirectory() + QStringLiteral( "/backdrop.jpg" ) );
    const QSize screen = page->screen()->size();
    if ( !backdrop.isNull() )
    {
        const QSize size = backdrop.size().scaled( screen, Qt::KeepAspectRatioByExpanding );
        const QPoint at = page->mapTo( page->window(), QPoint( 0, 0 ) );
        painter.drawPixmap( QRect( QPoint( ( screen.width() - size.width() ) / 2, ( screen.height() - size.height() ) / 2 ) - at, size ), backdrop );
    }
    painter.fillRect( page->rect(), QColor( 0, 0, 0, 77 ) );

    const QRect p = panel( page );
    painter.setPen( QPen( QColor( 255, 255, 255, 33 ), 1 ) );
    painter.setBrush( QColor( 28, 28, 31, 235 ) );
    painter.drawRoundedRect( QRectF( p ).adjusted( 0.5, 0.5, -0.5, -0.5 ), panelRadius, panelRadius );

    QFont font = page->font();
    font.setPixelSize( 30 );
    font.setBold( true );
    painter.setFont( font );
    painter.setPen( QColor( 0xf5, 0xf5, 0xf5 ) );
    painter.drawText( QRect( p.left(), p.top() + padding, p.width(), 38 ), Qt::AlignCenter, QObject::tr( "Select a Disk" ) );
    font.setPixelSize( 15 );
    font.setBold( false );
    painter.setFont( font );
    painter.setPen( QColor( 255, 255, 255, 148 ) );
    painter.drawText( QRect( p.left(), p.top() + padding + 48, p.width(), 24 ), Qt::AlignCenter,
                      QObject::tr( "Nothing is changed until you press Install at the end." ) );
}

// A disk: its picture, its maker's name for it and its size, on a rounded field while picked.
class DiskDelegate : public QStyledItemDelegate
{
public:
    using QStyledItemDelegate::QStyledItemDelegate;

    QSize sizeHint( const QStyleOptionViewItem&, const QModelIndex& ) const override { return QSize( 164, 142 ); }

    void paint( QPainter* painter, const QStyleOptionViewItem& option, const QModelIndex& index ) const override
    {
        // "SAMSUNG SSD 980 - 931.51 GiB (/dev/nvme0n1)", as the module names a disk.
        const QString all = index.data( Qt::DisplayRole ).toString();
        const int node = all.lastIndexOf( QStringLiteral( " (" ) );
        const QString front = node > 0 ? all.left( node ) : all;
        const int dash = front.lastIndexOf( QStringLiteral( " - " ) );
        const QString name = dash > 0 ? front.left( dash ) : front;
        const QString size = dash > 0 ? front.mid( dash + 3 ) : QString();
        const bool picked = option.state & QStyle::State_Selected;

        painter->save();
        painter->setRenderHint( QPainter::Antialiasing );
        const QRectF box = QRectF( option.rect ).adjusted( 4, 2, -4, -2 );
        if ( picked || ( option.state & QStyle::State_MouseOver ) )
        {
            painter->setPen( picked ? QPen( QColor( 0x0a, 0x84, 0xff ), 2 ) : QPen( Qt::NoPen ) );
            painter->setBrush( QColor( 255, 255, 255, picked ? 26 : 14 ) );
            painter->drawRoundedRect( box.adjusted( 1, 1, -1, -1 ), 14, 14 );
        }
        static QSvgRenderer picture( Calamares::Branding::instance()->componentDirectory() + QStringLiteral( "/disk.svg" ) );
        picture.render( painter, QRectF( box.center().x() - 36, box.top() + 10, 72, 72 ) );

        QFont font = option.font;
        font.setPixelSize( 13 );
        font.setBold( true );
        painter->setFont( font );
        painter->setPen( QColor( 0xf5, 0xf5, 0xf5 ) );
        const QRectF line( box.left() + 8, box.top() + 88, box.width() - 16, 18 );
        painter->drawText( line, Qt::AlignCenter, QFontMetrics( font ).elidedText( name, Qt::ElideMiddle, int( line.width() ) ) );
        font.setPixelSize( 12 );
        font.setBold( false );
        painter->setFont( font );
        painter->setPen( QColor( 255, 255, 255, 148 ) );
        painter->drawText( line.translated( 0, 18 ), Qt::AlignCenter, size );
        painter->restore();
    }
};

// The disks side by side, in place of the list that drops down, which stays, unseen, and is
// told what is picked: the module goes by it.
class DiskList : public QListView
{
public:
    DiskList( QComboBox* combo, QWidget* parent )
        : QListView( parent )
        , m_combo( combo )
    {
        setObjectName( QStringLiteral( "waveosDisks" ) );
        setFlow( QListView::LeftToRight );
        setWrapping( false );
        setSelectionMode( QAbstractItemView::SingleSelection );
        setVerticalScrollBarPolicy( Qt::ScrollBarAlwaysOff );
        setHorizontalScrollMode( QAbstractItemView::ScrollPerPixel );
        setMouseTracking( true );
        setFixedHeight( 150 );
        setItemDelegate( new DiskDelegate( this ) );
        connect( combo, &QComboBox::currentIndexChanged, this, [ this ]( int row ) { show( row ); } );
        connect( this, &QListView::clicked, this, [ this ]( const QModelIndex& index ) { m_combo->setCurrentIndex( index.row() ); } );
    }

    // The list has been filled, or filled anew.
    void follow()
    {
        if ( model() != m_combo->model() )
        {
            setModel( m_combo->model() );
            // Moved to with the keys.
            connect( selectionModel(), &QItemSelectionModel::currentRowChanged, this,
                     [ this ]( const QModelIndex& now ) { if ( now.isValid() ) m_combo->setCurrentIndex( now.row() ); } );
        }
        show( m_combo->currentIndex() );
        // In the middle while they all fit.
        const int spare = width() - model()->rowCount() * 164;
        setViewportMargins( qMax( 0, spare / 2 ), 0, 0, 0 );
    }

protected:
    void resizeEvent( QResizeEvent* event ) override
    {
        QListView::resizeEvent( event );
        if ( model() )
        {
            const int spare = width() - model()->rowCount() * 164;
            setViewportMargins( qMax( 0, spare / 2 ), 0, 0, 0 );
        }
    }

private:
    void show( int row )
    {
        if ( model() && row >= 0 )
        {
            const QSignalBlocker blocked( selectionModel() );
            setCurrentIndex( model()->index( row, 0 ) );
            viewport()->update();
        }
    }

    QComboBox* m_combo;
};
}  // namespace WaveOSDiskPage
