#pragma once

#include <QColor>
#include <QImage>
#include <QPointer>
#include <QQuickItem>
#include <QQuickPaintedItem>
#include <QRegion>
#include <QtQml/qqmlregistration.h>

// The three parts Liquid Wave is drawn with, for QML: GlassBackdrop (the window manager's
// blur behind it), GlassFace (its fill and the light on its rim) and GlassShadow. LiquidWave
// puts them together with the kit's figures; a program can also use them on their own.
//
// They came from the shell (shell/src/Glass.*), which has the same three under the same QML
// names and properties. Their C++ names here are their own, so that a program which still
// has the shell's copy and loads this module has two separate sets, not one taken for the
// other. Two sets must not both put glass in the same window: each asks the window
// manager for the whole window's blur, and the last to ask wins.

class DesignGlassHost;

// Has the window manager blur what is behind this item, and only behind it: the shape
// asked for is the item's own, with its corners rounded, wherever the item is in its
// window and however it is scaled. It follows the item as it moves, grows or fades, and
// asks for nothing while the item is hidden.
class DesignGlassBackdrop : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(GlassBackdrop)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    Q_PROPERTY(bool leftCornersOnly MEMBER m_leftCornersOnly NOTIFY changed)
    // Off, and nothing is blurred.
    Q_PROPERTY(bool active MEMBER m_active NOTIFY changed)
    // What is behind is also made stronger or weaker in these three ways, 1 leaving it
    // as it is. One window has one set: that of the first glass shown in it that sets
    // any of them.
    Q_PROPERTY(qreal contrast MEMBER m_contrast NOTIFY changed)
    Q_PROPERTY(qreal intensity MEMBER m_intensity NOTIFY changed)
    Q_PROPERTY(qreal saturation MEMBER m_saturation NOTIFY changed)
    // The item is taken as gone once it is fainter than this, so that a panel fading
    // away does not leave a blurred patch behind it.
    Q_PROPERTY(qreal floor MEMBER m_floor NOTIFY changed)
    // Only the glass in the window takes the pointer; the clear room around it, where
    // its shadow is, lets clicks through to what is under the window.
    Q_PROPERTY(bool maskInput MEMBER m_maskInput NOTIFY changed)
    // Whether the window manager blurs at all. Where it does not, the glass is drawn
    // nearly solid instead.
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit DesignGlassBackdrop(QQuickItem *parent = nullptr);
    ~DesignGlassBackdrop() override;

    bool available() const;
    void setAvailable(bool available);

    // Whether there is anything to blur behind just now.
    bool shown() const;
    // The item's shape in its window, corners rounded.
    QRegion shape() const;
    // The item's rectangle in its window.
    QRect box() const;
    bool masksInput() const { return m_maskInput; }
    qreal contrast() const { return m_contrast; }
    qreal intensity() const { return m_intensity; }
    qreal saturation() const { return m_saturation; }

Q_SIGNALS:
    void changed();
    void availableChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private:
    void join(QQuickWindow *window);
    void leave();

    QPointer<DesignGlassHost> m_host;
    qreal m_radius = 0;
    bool m_leftCornersOnly = false;
    qreal m_contrast = 1;
    qreal m_intensity = 1;
    qreal m_saturation = 1;
    qreal m_floor = 0.4;
    bool m_active = true;
    bool m_maskInput = false;
    bool m_available = true;
};

// The glass itself, drawn over the blur: its fill, the light that runs down from its top,
// the bright rim round its edge (brightest at the top left and the bottom right, where
// light catches a pane of glass), a fainter band just inside the rim, and a hairline
// round the outside that keeps the edge visible on a background of the same colour.
// Drawn once and kept; drawn again only when its size or a figure changes.
class DesignGlassFace : public QQuickPaintedItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(GlassFace)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    // How far the item reaches past the glass on every side, to have room for the
    // hairline.
    Q_PROPERTY(qreal outset MEMBER m_outset NOTIFY changed)
    Q_PROPERTY(QColor fill MEMBER m_fill NOTIFY changed)
    // The light at the top, and how far down the glass it reaches (0 to 1).
    Q_PROPERTY(QColor sheen MEMBER m_sheen NOTIFY changed)
    Q_PROPERTY(qreal sheenReach MEMBER m_sheenReach NOTIFY changed)
    Q_PROPERTY(qreal rimWidth MEMBER m_rimWidth NOTIFY changed)
    Q_PROPERTY(QColor rimBright MEMBER m_rimBright NOTIFY changed)
    Q_PROPERTY(QColor rimDim MEMBER m_rimDim NOTIFY changed)
    // The light on the rim from the top left only, falling to rimDim on the far side, as
    // Search's has it; otherwise from the top left and the bottom right alike.
    Q_PROPERTY(bool rimOneSided MEMBER m_rimOneSided NOTIFY changed)
    Q_PROPERTY(qreal innerWidth MEMBER m_innerWidth NOTIFY changed)
    Q_PROPERTY(QColor innerBright MEMBER m_innerBright NOTIFY changed)
    Q_PROPERTY(QColor innerDim MEMBER m_innerDim NOTIFY changed)
    Q_PROPERTY(QColor hairline MEMBER m_hairline NOTIFY changed)
    // Inside the rim: the shadow its top casts on the glass, at its deepest, and how far in
    // it reaches; the light the glass catches along its bottom and sides, at the rim, and
    // how far in it fades.
    Q_PROPERTY(QColor innerShadow MEMBER m_innerShadow NOTIFY changed)
    Q_PROPERTY(qreal innerShadowDepth MEMBER m_innerShadowDepth NOTIFY changed)
    Q_PROPERTY(QColor innerGlow MEMBER m_innerGlow NOTIFY changed)
    Q_PROPERTY(qreal innerGlowDepth MEMBER m_innerGlowDepth NOTIFY changed)

public:
    explicit DesignGlassFace(QQuickItem *parent = nullptr);
    void paint(QPainter *painter) override;

Q_SIGNALS:
    void changed();

private:
    qreal m_radius = 0;
    qreal m_outset = 1;
    QColor m_fill = Qt::transparent;
    QColor m_sheen = Qt::transparent;
    qreal m_sheenReach = 0.5;
    qreal m_rimWidth = 1;
    QColor m_rimBright = Qt::transparent;
    QColor m_rimDim = Qt::transparent;
    bool m_rimOneSided = false;
    qreal m_innerWidth = 1;
    QColor m_innerBright = Qt::transparent;
    QColor m_innerDim = Qt::transparent;
    QColor m_hairline = Qt::transparent;
    QColor m_innerShadow = Qt::transparent;
    qreal m_innerShadowDepth = 0;
    QColor m_innerGlow = Qt::transparent;
    qreal m_innerGlowDepth = 0;
};

// The shadow a pane of glass casts: a wide soft one below it and a tight one right under
// its edge. Nothing of it is drawn under the glass, which would only make the glass
// darker. The blurring is done once, on a small piece that is then stretched to the
// size of the panel, so a panel that grows or shrinks costs nothing more.
class DesignGlassShadow : public QQuickPaintedItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(GlassShadow)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    // How far the item reaches past the glass on each side. The shadow is cut off
    // where the item ends.
    Q_PROPERTY(qreal leftMargin MEMBER m_left NOTIFY changed)
    Q_PROPERTY(qreal topMargin MEMBER m_top NOTIFY changed)
    Q_PROPERTY(qreal rightMargin MEMBER m_right NOTIFY changed)
    Q_PROPERTY(qreal bottomMargin MEMBER m_bottom NOTIFY changed)
    // The wide shadow: its colour, how far down it is moved and how soft it is (the
    // blur as CSS counts it, twice the Gaussian's sigma).
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY changed)
    Q_PROPERTY(qreal offset MEMBER m_offset NOTIFY changed)
    Q_PROPERTY(qreal blur MEMBER m_blur NOTIFY changed)
    // The tight one.
    Q_PROPERTY(QColor contactColor MEMBER m_contactColor NOTIFY changed)
    Q_PROPERTY(qreal contactOffset MEMBER m_contactOffset NOTIFY changed)
    Q_PROPERTY(qreal contactBlur MEMBER m_contactBlur NOTIFY changed)

public:
    explicit DesignGlassShadow(QQuickItem *parent = nullptr);
    void paint(QPainter *painter) override;

Q_SIGNALS:
    void changed();

private:
    void build(qreal scale);

    qreal m_radius = 0;
    qreal m_left = 0;
    qreal m_top = 0;
    qreal m_right = 0;
    qreal m_bottom = 0;
    QColor m_color = Qt::transparent;
    qreal m_offset = 0;
    qreal m_blur = 0;
    QColor m_contactColor = Qt::transparent;
    qreal m_contactOffset = 0;
    qreal m_contactBlur = 0;

    // The piece: a small panel with its shadow round it, at the screen's scale. `m_pad`
    // is how far the shadow reaches past the panel in it and `m_cap` how much of each
    // corner is not stretched, both in the interface's units.
    QImage m_tile;
    qreal m_tileScale = 0;
    int m_pad = 0;
    int m_cap = 0;
    // The whole shadow of glass too small for the piece, at that glass's own size.
    QImage m_whole;
};
