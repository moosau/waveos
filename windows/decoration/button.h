#pragma once

#include <KDecoration3/DecorationButton>

#include <QVariantList>

namespace WaveOS
{
class Decoration;

// One of the three round buttons at the left of the title bar.
class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT
public:
    Button(KDecoration3::DecorationButtonType type, Decoration *decoration, QObject *parent);
    // How the preview in the settings window creates one.
    Button(QObject *parent, const QVariantList &arguments);

    void paint(QPainter *painter, const QRectF &repaintArea) override;
};
}
