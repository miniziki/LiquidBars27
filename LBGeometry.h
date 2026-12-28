// Pure C bar geometry in points, y pointing down. It has no Apple dependencies
// so tests/preview.c can check and render the same numbers off-device.
#pragma once
#include <math.h>
#include <stdbool.h>

typedef struct { double x, y, w, h; } LBRect;

static inline double LBClamp(double v, double lo, double hi) { return fmax(lo, fmin(hi, v)); }

// ---- Tab bar --------------------------------------------------------------
// The bar asks UIKit for a little more height, so the pill can float above the
// safe area while UIKit keeps scroll view insets correct on its own.
#define LB_TAB_EXTRA_HEIGHT 10.0
#define LB_TAB_TOP 3.0
#define LB_TAB_LIFT 4.0
#define LB_TAB_MAX_WIDTH 560.0
#define LB_TAB_PADDING 5.0

static inline LBRect LBTabPill(double barW, double barH, double safeBottom, double margin) {
    double room = barH - safeBottom;
    double w = fmin(barW - 2 * margin, LB_TAB_MAX_WIDTH);
    double h = LBClamp(room - LB_TAB_TOP - LB_TAB_LIFT, 0, 58);
    return (LBRect){(barW - w) / 2, LB_TAB_TOP, w, h};
}

// Equal slots inside the pill. The stock button height is kept because
// UITabBarButton lays out its icon and label from it.
static inline LBRect LBTabSlot(LBRect pill, int i, int count, double buttonH) {
    double w = (pill.w - 2 * LB_TAB_PADDING) / count;
    return (LBRect){pill.x + LB_TAB_PADDING + i * w, pill.y + (pill.h - buttonH) / 2, w, buttonH};
}

static inline LBRect LBTabSelection(LBRect pill, LBRect slot) {
    return (LBRect){slot.x, pill.y + 4, slot.w, pill.h - 8};
}

// ---- Navigation buttons ---------------------------------------------------
#define LB_NAV_HEIGHT 38.0
#define LB_NAV_PADDING 11.0
#define LB_NAV_EDGE 6.0

// content is the union of the visible icons and labels, in bar coordinates.
// A single icon becomes a circle; anything wider becomes a pill.
static inline LBRect LBNavPill(LBRect content, double midY, double barW) {
    double h = LB_NAV_HEIGHT;
    double w = fmin(fmax(h, content.w + 2 * LB_NAV_PADDING), barW - 2 * LB_NAV_EDGE);
    double x = LBClamp(content.x + content.w / 2 - w / 2, LB_NAV_EDGE, barW - LB_NAV_EDGE - w);
    return (LBRect){x, midY - h / 2, w, h};
}

// Very wide clusters are custom title or search layouts, not buttons.
static inline bool LBNavContentFits(LBRect content, double barW) {
    return content.w > 0 && content.h > 0 && content.w < barW * 0.62;
}

// ---- Toolbar --------------------------------------------------------------
static inline LBRect LBToolbarPill(double barW, double barH, double margin) {
    double h = LBClamp(barH, 0, 48);
    return (LBRect){margin, (barH - h) / 2, barW - 2 * margin, h};
}

// ---- Glass finish ---------------------------------------------------------
// Rim opacity from the lit top-leading corner to the bottom-trailing one.
#define LB_RIM_STOPS 4
static const double LBRimLocations[LB_RIM_STOPS] = {0.0, 0.35, 0.7, 1.0};

static inline double LBRimAlpha(int stop, double intensity, bool dark) {
    static const double light[LB_RIM_STOPS] = {1.00, 0.55, 0.25, 0.50};
    static const double night[LB_RIM_STOPS] = {0.62, 0.24, 0.08, 0.22};
    return LBClamp((dark ? night : light)[stop] * (0.25 + 1.25 * intensity), 0, 1);
}

static inline double LBShadowAlpha(bool dark) { return dark ? 0.40 : 0.14; }
#define LB_SHADOW_RADIUS 12.0
#define LB_SHADOW_Y 4.0
