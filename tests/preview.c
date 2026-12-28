// Checks the shipped geometry, then writes the README images as HTML.
//   cc tests/preview.c -lm -o preview && ./preview tests/out
// tests/render.sh turns the HTML into docs/images/*.png.
#include "../LBGeometry.h"
#include <stdio.h>
#include <string.h>

static FILE *out;
#define P(...) fprintf(out, __VA_ARGS__)

// ---- Checks ---------------------------------------------------------------
static int problems;
static void check(bool ok, const char *what, double a, double b) {
    if (!ok) { problems++; fprintf(stderr, "FAIL %s (%.2f, %.2f)\n", what, a, b); }
}
static bool inside(LBRect a, LBRect b) {
    return a.x >= b.x - 1e-6 && a.y >= b.y - 1e-6 && a.x + a.w <= b.x + b.w + 1e-6 && a.y + a.h <= b.y + b.h + 1e-6;
}

static void run_checks(void) {
    const double widths[] = {320, 375, 390, 414, 430, 667, 896};
    for (int w = 0; w < 7; w++) for (double inset = 8; inset <= 32; inset += 1) {
        double W = widths[w];
        for (int compact = 0; compact < 2; compact++) for (int home = 0; home < 2; home++) {
            double safe = home ? 0 : (compact ? 21 : 34), row = compact ? 32 : 49, buttonH = compact ? 32 : 48;
            double H = row + safe + LB_TAB_EXTRA_HEIGHT;
            LBRect pill = LBTabPill(W, H, safe, inset);
            check(inside(pill, (LBRect){inset, 0, W - 2 * inset, H - safe}), "tab pill leaves its area", W, inset);
            check(H - safe - (pill.y + pill.h) >= LB_TAB_LIFT - 1e-6, "tab pill is not lifted", W, inset);
            check(fabs(pill.x + pill.w / 2 - W / 2) < 1e-6, "tab pill off centre", W, inset);
            for (int n = 1; n <= 5; n++) {
                double end = pill.x + LB_TAB_PADDING;
                for (int i = 0; i < n; i++) {
                    LBRect s = LBTabSlot(pill, i, n, buttonH);
                    check(inside(s, pill), "tab item leaves the pill", W, n);
                    check(fabs(s.x - end) < 1e-6, "tab items overlap", W, n);
                    check(inside(LBTabSelection(pill, s), pill), "selection leaves the pill", W, n);
                    // Laying out again from the result must not move anything.
                    LBRect again = LBTabSlot(pill, i, n, s.h);
                    check(!memcmp(&again, &s, sizeof s), "tab layout is not stable", W, n);
                    end = s.x + s.w;
                }
            }
        }
        LBRect bar = LBToolbarPill(W, 44, inset);
        check(inside(bar, (LBRect){0, 0, W, 44}) && bar.w > 0, "toolbar pill leaves the bar", W, inset);
    }
    for (int w = 0; w < 7; w++) for (double x = 0; x < widths[w]; x += 3) for (double cw = 1; cw < widths[w]; cw += 7) {
        LBRect c = {x, 10, cw, 24};
        if (!LBNavContentFits(c, widths[w]) || x + cw > widths[w]) continue;
        LBRect p = LBNavPill(c, 22, widths[w]);
        check(p.w >= p.h, "nav pill narrower than a circle", x, cw);
        check(p.x >= LB_NAV_EDGE - 1e-6 && p.x + p.w <= widths[w] - LB_NAV_EDGE + 1e-6, "nav pill off screen", x, cw);
    }
    for (int i = 0; i < LB_RIM_STOPS; i++) for (double k = 0; k <= 1; k += 0.1) for (int d = 0; d < 2; d++) {
        double a = LBRimAlpha(i, k, d);
        check(a >= 0 && a <= 1 && a <= LBRimAlpha(0, k, d) + 1e-9, "rim is not brightest at the top", i, k);
    }
}

// ---- Rendering ------------------------------------------------------------
static const char *glyph(const char *n) {
    if (!strcmp(n, "back")) return "<path d='M15 4.5 7.5 12l7.5 7.5'/>";
    if (!strcmp(n, "share")) return "<path d='M12 15V3.5M8 7l4-3.8L16 7M8 10.5H5.5v10h13v-10H16'/>";
    if (!strcmp(n, "more")) return "<g fill='currentColor' stroke='none'><circle cx='5' cy='12' r='1.9'/><circle cx='12' cy='12' r='1.9'/><circle cx='19' cy='12' r='1.9'/></g>";
    if (!strcmp(n, "home")) return "<path fill='currentColor' d='M12 3.6 3.6 11v9h6v-5.6h4.8V20h6v-9z'/>";
    if (!strcmp(n, "search")) return "<circle cx='10.5' cy='10.5' r='6.5'/><path d='m15.5 15.5 5 5'/>";
    if (!strcmp(n, "heart")) return "<path d='M12 20S3.5 15 3.5 9.2C3.5 6 5.8 4.3 8 4.3c1.800 0 3.200 1 4 2.600.8-1.600 2.200-2.600 4-2.600 2.200 0 4.500 1.700 4.500 4.900C20.500 15 12 20 12 20z'/>";
    if (!strcmp(n, "person")) return "<circle cx='12' cy='8' r='4'/><path d='M4.500 20.500c.6-4.200 3.600-6 7.500-6s6.900 1.800 7.500 6'/>";
    if (!strcmp(n, "trash")) return "<path d='M4.500 6.500h15M9.500 6V4h5v2M6.500 6.500l.9 14h9.200l.9-14'/>";
    if (!strcmp(n, "folder")) return "<path d='M3.500 19V5.500h6l2 2.500h9v11z'/>";
    if (!strcmp(n, "reply")) return "<path d='M10 5 3.500 11 10 17v-3.800c5 0 8 1.300 10.500 5.300C20 12.500 16.500 9 10 8.800z'/>";
    return "<path d='M4.500 19.500l1-4.500L16 4.500l3.500 3.500L9 18.500zM13.500 7l3.500 3.500'/>"; // compose
}

static void icon(const char *n, double cx, double cy, double s, const char *color) {
    P("<svg class=i viewBox='0 0 24 24' style='left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;color:%s'>%s</svg>",
      cx - s / 2, cy - s / 2, s, s, color, glyph(n));
}

static void glass(LBRect r, bool dark, double rim) {
    P("<div class='g %s' style='left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;box-shadow:0 %.0fpx %.0fpx rgba(0,0,0,%.2f)'><i style='background:linear-gradient(165deg",
      dark ? "gd" : "gl", r.x, r.y, r.w, r.h, LB_SHADOW_Y, LB_SHADOW_RADIUS * 2, LBShadowAlpha(dark));
    for (int i = 0; i < LB_RIM_STOPS; i++) P(",rgba(255,255,255,%.3f) %.0f%%", LBRimAlpha(i, rim, dark), LBRimLocations[i] * 100);
    P(")'></i></div>");
}

static LBRect at(LBRect r, double dx, double dy) { r.x += dx; r.y += dy; return r; }

#define W 414.0
static void nav(double top, bool dark) {
    const char *ink = dark ? "#fff" : "#111", *tint = dark ? "#4aa3ff" : "#0a6cff";
    LBRect back = LBNavPill((LBRect){18, 10, 12, 22}, 22, W);
    glass(at(back, 0, top), dark, 0.6);
    icon("back", back.x + back.w / 2 - 1, top + 22, 23, tint);
    LBRect actions = LBNavPill((LBRect){W - 82, 10, 62, 22}, 22, W);
    glass(at(actions, 0, top), dark, 0.6);
    icon("share", actions.x + LB_NAV_PADDING + 11, top + 22, 23, tint);
    icon("more", actions.x + actions.w - LB_NAV_PADDING - 11, top + 22, 23, tint);
    P("<div class=t style='top:%.0fpx;color:%s'>Trips</div>", top + 11, ink);
}

static void tabs(double top, double H, double safe, bool dark) {
    const char *names[] = {"home", "search", "heart", "person"}, *labels[] = {"Home", "Search", "Saved", "Profile"};
    LBRect pill = LBTabPill(W, H, safe, 16);
    glass(at(pill, 0, top), dark, 0.6);
    LBRect sel = at(LBTabSelection(pill, LBTabSlot(pill, 0, 4, 48)), 0, top);
    P("<div class=s style='left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;background:rgba(118,118,128,%.2f)'></div>", sel.x, sel.y, sel.w, sel.h, dark ? .34 : .16);
    for (int i = 0; i < 4; i++) {
        LBRect s = LBTabSlot(pill, i, 4, 48);
        const char *c = i == 0 ? (dark ? "#4aa3ff" : "#0a6cff") : (dark ? "#d8d8de" : "#3c3c43");
        icon(names[i], s.x + s.w / 2, top + s.y + 18, 24, c);
        P("<div class=l style='left:%.2fpx;top:%.2fpx;width:%.2fpx;color:%s'>%s</div>", s.x, top + s.y + 31, s.w, c, labels[i]);
    }
}

static void toolbar(double top, bool dark) {
    const char *names[] = {"trash", "folder", "reply", "compose"};
    LBRect pill = LBToolbarPill(W, 44, 16);
    glass(at(pill, 0, top), dark, 0.6);
    for (int i = 0; i < 4; i++) icon(names[i], pill.x + 34 + i * (pill.w - 68) / 3, top + 22, 24, dark ? "#4aa3ff" : "#0a6cff");
}

static void begin(const char *dir, const char *name, int w, int h, const char *body) {
    char path[512];
    snprintf(path, sizeof path, "%s/%s.html", dir, name);
    out = fopen(path, "wb");
    P("<!doctype html><meta charset=utf-8><style>/*FONT*/"
      "*{box-sizing:border-box}body{margin:0;width:%dpx;height:%dpx;overflow:hidden;position:relative;font-family:'Segoe UI',system-ui,sans-serif;%s}"
      ".g,.i,.s,.l,.t,.c{position:absolute}.g{border-radius:999px;-webkit-backdrop-filter:blur(9px) saturate(1.7);backdrop-filter:blur(9px) saturate(1.7)}"
      ".gl{background:rgba(255,255,255,.48)}.gd{background:rgba(34,34,40,.50)}"
      ".g i{position:absolute;inset:0;border-radius:999px;padding:1.300px;-webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;mask-composite:exclude}"
      ".i{fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}.s{border-radius:999px}"
      ".l{text-align:center;font-size:10.500px;font-weight:600}.t{left:0;width:%.0fpx;text-align:center;font-size:17px;font-weight:600}"
      "h1{font-family:Rounded,'Segoe UI',sans-serif;font-weight:700;margin:0}</style>", w, h, body, W);
}

static void card(double x, double y, double w, double h, const char *fill) {
    P("<div class=c style='left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;border-radius:22px;background:%s'></div>", x, y, w, h, fill);
}
static const char *fills[] = {"linear-gradient(135deg,#ff9a5a,#ff4f81)", "linear-gradient(135deg,#35c3f3,#4a6cf7)",
                              "linear-gradient(135deg,#7ee08a,#17a58b)", "linear-gradient(135deg,#c08bff,#6a4df5)",
                              "linear-gradient(135deg,#ffd35c,#ff8a3d)", "linear-gradient(135deg,#ff86b5,#b04df0)"};

static void banner(const char *dir) {
    begin(dir, "banner", 1600, 760, "color:#fff;background:linear-gradient(125deg,#0b1b3f,#3a2a7d 48%,#c4567a)");
    P("<h1 style='position:absolute;left:100px;top:232px;font-size:88px'>LiquidBars27</h1>"
      "<div style='position:absolute;left:104px;top:352px;width:640px;font-size:33px;line-height:1.350;opacity:.9'>iOS 27 Liquid Glass bars &amp; buttons<br>for iOS 18.6 rootless jailbreaks</div>");
    // Screen is 414 pt wide with an XS Max notch, shortened to fit.
    double H = 860, k = 0.800;
    P("<div style='position:absolute;left:1010px;top:26px;transform:scale(%.3f);transform-origin:0 0;width:438px;height:%.0fpx;border-radius:62px;background:#08080a;box-shadow:0 40px 90px #0008'>"
      "<div style='position:absolute;left:12px;top:12px;width:414px;height:%.0fpx;border-radius:50px;overflow:hidden;background:#f4f2fa'>", k, H + 24, H);
    card(-10, -30, 434, 280, fills[1]); card(16, 266, 183, 170, fills[0]); card(215, 266, 183, 170, fills[2]);
    card(16, 452, 382, 190, fills[3]); card(16, 658, 183, 190, fills[4]); card(215, 658, 183, 190, fills[5]);
    P("<div class=c style='left:102px;top:0;width:210px;height:30px;border-radius:0 0 20px 20px;background:#08080a'></div>"
      "<div class=c style='left:36px;top:13px;font-size:16px;font-weight:700;color:#fff'>9:41</div>"
      "<svg class=c viewBox='0 0 68 14' style='left:322px;top:17px;width:68px;height:14px' fill='#fff'><rect x='0' y='8.500' width='3.300' height='5' rx='1.650'/><rect x='5' y='6' width='3.300' height='7.500' rx='1.650'/><rect x='10' y='3.200' width='3.300' height='10.300' rx='1.650'/><rect x='15' y='.5' width='3.300' height='13' rx='1.650'/><rect x='38' y='.3' width='25' height='13.400' rx='4.200'/><path d='M64 4.700a4 4 0 0 1 0 4.600z'/><g fill='none' stroke='#fff' stroke-width='2.700' stroke-linecap='round'><path d='M23.200 4.600a10.500 10.500 0 0 1 11 0M25.500 8.500a6 6 0 0 1 6.400 0'/></g><circle cx='28.700' cy='11.800' r='1.700'/></svg>");
    nav(44, false);
    tabs(H - 93, 93, 34, false);
    P("<div class=c style='left:137px;top:%.0fpx;width:140px;height:5px;border-radius:3px;background:#0b0b0d'></div></div></div>", H - 13);
    fclose(out);
}

static void modes(const char *dir) {
    begin(dir, "modes", 1600, 1000, "background:#e9e9ef;color:#222");
    const char *rows[] = {"Navigation buttons", "Toolbar", "Tab bar"};
    for (int r = 0; r < 3; r++) P("<div style='position:absolute;left:40px;top:%dpx;width:200px;font-size:27px;font-weight:600;line-height:1.250'>%s</div>", 200 + r * 304, rows[r]);
    for (int d = 0; d < 2; d++) {
        P("<div style='position:absolute;left:%dpx;top:28px;width:640px;text-align:center;font-size:27px;font-weight:600'>%s</div>", 256 + d * 664, d ? "Dark Mode" : "Light Mode");
        for (int r = 0; r < 3; r++) {
            P("<div style='position:absolute;left:%dpx;top:%dpx;width:414px;height:184px;transform:scale(1.5459);transform-origin:0 0;border-radius:18px;overflow:hidden;background:%s'>",
              256 + d * 664, 84 + r * 304, d ? "#101014" : "#ffffff");
            if (d) P("<div style='filter:brightness(.62)'>");
            card(-30, 18 + r * 6, 170, 150, fills[(r * 2) % 6]); card(152, 8, 120, 92, fills[(r * 2 + 1) % 6]);
            card(152, 112, 120, 92, fills[(r * 2 + 3) % 6]); card(284, 26 - r * 5, 170, 136, fills[(r * 2 + 4) % 6]);
            if (d) P("</div>");
            if (r == 0) nav(70, d); else if (r == 1) toolbar(70, d); else tabs(62, 93, 34, d);
            P("</div>");
        }
    }
    fclose(out);
}

int main(int argc, char **argv) {
    run_checks();
    fprintf(stderr, "geometry problems: %d\n", problems);
    if (argc > 1) { banner(argv[1]); modes(argv[1]); }
    return problems != 0;
}
