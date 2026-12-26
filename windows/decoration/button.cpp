#include "button.h"

#include "buttons.h"
#include "decoration.h"
#include "look.h"

#include <KDecoration3/DecoratedWindow>

#include <QPainter>

namespace WaveOS
{
namespace
{
WindowButton kindOf(KDecoration3::DecorationButtonType type)
{
    switch (type) {
    case KDecoration3::DecorationButtonType::Close:
        return WindowButton::Close;
    case KDecoration3::DecorationButtonType::Minimize:
        return WindowButton::Minimize;
    default:
        return WindowButton::Zoom;
    }
}
}

Button::Button(KDecoration3::DecorationButtonType type, Decoration *decoration, QObject *parent)
    : KDecoration3::DecorationButton(type, decoration, parent)
{
    setGeometry(QRectF(0, 0, Look::buttonSize, Look::buttonSize));
}

Button::Button(QObject *parent, const QVariantList &arguments)
    : Button(arguments.at(0).value<KDecoration3::DecorationButtonType>(), arguments.at(1).value<Decoration *>(), parent)
{
}

// How a button looks is in shared/window/buttons.cpp, with the windows that draw their
// own; here is only what state this one is in.
void Button::paint(QPainter *painter, const QRectF &)
{
    const auto *owner = qobject_cast<Decoration *>(decoration());
    if (!owner) {
        return;
    }
    WindowButtonState state;
    // Coloured in the window in use, and in any window while the pointer is over the
    // three of them.
    state.hovered = owner->buttonsHovered();
    state.lit = isEnabled() && (owner->window()->isActive() || state.hovered);
    state.pressed = isPressed();
    paintWindowButton(painter, geometry(), kindOf(type()), state, owner->scheme());
}
}
