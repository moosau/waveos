#pragma once

#include "look.h"

#include <KDecoration3/Decoration>

#include <QRectF>
#include <QVariantList>

class QHoverEvent;

namespace KDecoration3
{
class DecorationButtonGroup;
}

namespace WaveOS
{
// The frame KWin puts around a window: a title bar with three round buttons and the
// title at the left, round corners, a hairline around it and a shadow. What it looks like
// is in look.h.
class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT
public:
    explicit Decoration(QObject *parent = nullptr, const QVariantList &arguments = QVariantList());

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // Dark or light, going by the colour the window's title bar is given.
    const Look::Scheme &scheme() const;
    // The window is an alert: a dialog that holds up its app and cannot be resized. WaveOS
    // gives those no title bar; what they say and their buttons are all there is.
    bool isAlert() const;
    // The pointer is over the three buttons, or between them: all three then show their
    // signs, and are coloured even in a window that is not in use.
    bool buttonsHovered() const;

protected:
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    QColor titleBarColor() const;
    void updateLayout();
    void updateFrame();
    void updateShadow();
    void setButtonsHovered(bool hovered);
    // Where the three buttons are, with a little room around them.
    QRectF buttonsArea() const;

    KDecoration3::DecorationButtonGroup *m_buttons = nullptr;
    bool m_buttonsHovered = false;
};
}
