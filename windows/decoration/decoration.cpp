#include "decoration.h"

#include "button.h"
#include "shadow.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>

#include <QHoverEvent>
#include <QLinearGradient>
#include <QPaintDevice>
#include <QPainter>
#include <QPainterPath>
#include <QPen>
#include <QRegularExpression>

K_PLUGIN_FACTORY_WITH_JSON(WaveOSDecorationFactory, "metadata.json", registerPlugin<WaveOS::Decoration>(); registerPlugin<WaveOS::Button>();)

namespace
{
// The title as WaveOS shows it: KDE's apps end theirs with their own name ("hostname —
// Kate", "~ — bash — Konsole"), which WaveOS never does, and which is not even the
// name the app goes by (TextEdit, Terminal). The last part goes when it is the app's own
// name, which is a word of its window class ("kate org.kde.kate"). A title that is only
// that name goes altogether, as a window with no document has none (KCalc's "KCalc").
QString cleanTitle(const QString &caption, const QString &windowClass)
{
    static const QString separator = QStringLiteral(" — ");
    QStringList words = windowClass.toLower().split(QRegularExpression(QStringLiteral("[\\s.]+")), Qt::SkipEmptyParts);
    // WaveOS's own whose window class is not what they are called: Files and Store.
    if (words.contains(QLatin1String("files"))) {
        words.append(QStringLiteral("files"));
    } else if (words.contains(QLatin1String("store"))) {
        words.append(QStringLiteral("store"));
    }
    const auto isAppName = [&words](const QString &text) {
        return words.contains(text.trimmed().toLower().remove(QLatin1Char(' ')));
    };
    if (isAppName(caption)) {
        return QString();
    }
    const int at = caption.lastIndexOf(separator);
    if (at <= 0) {
        return caption;
    }
    return isAppName(caption.mid(at + separator.size())) ? caption.left(at) : caption;
}
}

namespace WaveOS
{
Decoration::Decoration(QObject *parent, const QVariantList &arguments)
    : KDecoration3::Decoration(parent, arguments)
{
}

bool Decoration::init()
{
    // Always these three, in this order, whatever buttons the system settings list.
    m_buttons = new KDecoration3::DecorationButtonGroup(this);
    m_buttons->setSpacing(Look::buttonSpacing);
    for (const auto type : {KDecoration3::DecorationButtonType::Close, KDecoration3::DecorationButtonType::Minimize, KDecoration3::DecorationButtonType::Maximize}) {
        m_buttons->addButton(new Button(type, this, m_buttons));
    }

    const auto *decorated = window();
    connect(decorated, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateLayout);
    connect(decorated, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateFrame);
    connect(decorated, &KDecoration3::DecoratedWindow::paletteChanged, this, &Decoration::updateFrame);
    connect(decorated, &KDecoration3::DecoratedWindow::paletteChanged, this, &Decoration::updateShadow);
    connect(decorated, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateShadow);
    connect(decorated, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateFrame);
    // The hairline is one pixel of the screen the window is on.
    connect(decorated, &KDecoration3::DecoratedWindow::nextScaleChanged, this, &Decoration::updateFrame);
    connect(decorated, &KDecoration3::DecoratedWindow::activeChanged, this, [this] {
        update();
    });
    connect(decorated, &KDecoration3::DecoratedWindow::captionChanged, this, [this] {
        update();
    });

    setOpaque(false);
    updateLayout();
    updateFrame();
    updateShadow();
    return true;
}

bool Decoration::isAlert() const
{
    return window()->isModal() && !window()->isResizeable();
}

QColor Decoration::titleBarColor() const
{
    const auto group = window()->isActive() ? KDecoration3::ColorGroup::Active : KDecoration3::ColorGroup::Inactive;
    return window()->color(group, KDecoration3::ColorRole::TitleBar);
}

const Look::Scheme &Decoration::scheme() const
{
    return titleBarColor().lightness() < 128 ? Look::dark : Look::light;
}

void Decoration::updateLayout()
{
    const qreal barHeight = isAlert() ? 0 : Look::titleBarHeight;
    setBorders(QMarginsF(0, barHeight, 0, 0));
    setTitleBar(QRectF(0, 0, window()->width(), barHeight));
    m_buttons->setPos(QPointF(Look::titleBarPadding, Look::titleBarPadding));
    for (auto *button : m_buttons->buttons()) {
        button->setVisible(!isAlert());
    }
    update();
}

bool Decoration::buttonsHovered() const
{
    return m_buttonsHovered;
}

QRectF Decoration::buttonsArea() const
{
    const qreal room = Look::titleBarPadding / 2;
    return m_buttons->geometry().adjusted(-room, -room, room, room);
}

void Decoration::setButtonsHovered(bool hovered)
{
    if (hovered != m_buttonsHovered) {
        m_buttonsHovered = hovered;
        update(buttonsArea());
    }
}

void Decoration::hoverMoveEvent(QHoverEvent *event)
{
    KDecoration3::Decoration::hoverMoveEvent(event);
    setButtonsHovered(!isAlert() && buttonsArea().contains(event->position()));
}

void Decoration::hoverLeaveEvent(QHoverEvent *event)
{
    KDecoration3::Decoration::hoverLeaveEvent(event);
    setButtonsHovered(false);
}

// The corners, the hairline around the edge and the room to grab it by: none of them for
// a window that fills the screen.
void Decoration::updateFrame()
{
    const bool framed = !window()->isMaximized();
    const KDecoration3::BorderRadius radius(framed ? (isAlert() ? Look::alertCornerRadius : Look::cornerRadius) : 0);
    // KWin draws the line just outside the window, between it and its shadow, and rounds
    // its width to whole pixels of the screen.
    const qreal hairline = Look::outlineWidth / qMax(1.0, window()->nextScale());

    setBorderRadius(radius);
    setBorderOutline(framed ? KDecoration3::BorderOutline(hairline, scheme().outline, radius) : KDecoration3::BorderOutline());
    setResizeOnlyBorders(framed ? QMarginsF(Look::resizeMargin, Look::resizeMargin, Look::resizeMargin, Look::resizeMargin) : QMarginsF());
    update();
}

void Decoration::updateShadow()
{
    // Four shadows at most, shared by every window: dark or light, in use or not.
    static std::shared_ptr<KDecoration3::DecorationShadow> shadows[2][2];
    const bool isDark = &scheme() == &Look::dark;
    const bool active = window()->isActive();

    auto &shadow = shadows[isDark][active];
    if (!shadow) {
        shadow = makeShadow(active ? scheme().activeShadow : scheme().inactiveShadow);
    }
    setShadow(shadow);
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    if (isAlert()) {
        return;
    }
    const qreal width = size().width();
    const qreal height = Look::titleBarHeight;
    const qreal radius = window()->isMaximized() ? 0 : Look::cornerRadius;
    // One pixel of the screen, in the painter's measure.
    const qreal pixel = 1.0 / qMax(1.0, painter->device()->devicePixelRatioF());

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);

    // The bar: round at the top corners, square where it meets the window.
    QPainterPath bar;
    bar.moveTo(0, height);
    bar.lineTo(0, radius);
    bar.arcTo(0, 0, 2 * radius, 2 * radius, 180, -90);
    bar.lineTo(width - radius, 0);
    bar.arcTo(width - 2 * radius, 0, 2 * radius, 2 * radius, 90, -90);
    bar.lineTo(width, height);
    bar.closeSubpath();
    painter->fillPath(bar, titleBarColor());
    painter->fillRect(QRectF(0, height - Look::separatorWidth, width, Look::separatorWidth), scheme().separator);

    // The light a dark window catches along its top edge: brightest across the top, gone
    // by the time the corners have turned down into the sides.
    if (radius > 0 && scheme().topRim.alpha() > 0) {
        const qreal inset = pixel / 2;
        const qreal turn = 2 * (radius - inset);
        QPainterPath rim;
        rim.moveTo(inset, radius);
        rim.arcTo(inset, inset, turn, turn, 180, -90);
        rim.lineTo(width - radius, inset);
        rim.arcTo(width - inset - turn, inset, turn, turn, 90, -90);
        QLinearGradient fade(0, 0, 0, radius);
        fade.setColorAt(0, scheme().topRim);
        QColor none = scheme().topRim;
        none.setAlpha(0);
        fade.setColorAt(1, none);
        painter->strokePath(rim, QPen(QBrush(fade), pixel, Qt::SolidLine, Qt::FlatCap));
    }

    QFont font = settings()->font();
    font.setBold(true);
    font.setPixelSize(Look::titlePixelSize);
    painter->setFont(font);
    painter->setPen(window()->isActive() ? scheme().title : scheme().idleTitle);
    const qreal titleLeft = m_buttons->geometry().right() + Look::titleGap;
    const QRectF titleArea(titleLeft, 0, width - titleLeft - Look::titleBarPadding, height - Look::separatorWidth);
    const QString title = painter->fontMetrics().elidedText(cleanTitle(window()->caption(), window()->windowClass()), Qt::ElideRight, int(titleArea.width()));
    painter->drawText(titleArea, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextSingleLine, title);

    painter->restore();

    m_buttons->paint(painter, repaintArea);
}
}

#include "decoration.moc"
