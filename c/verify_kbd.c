/* Self-check: resolve every evdev keycode we emit back through the same
   xkbcommon keymap that gets uploaded to the compositor, and confirm it
   produces the intended character.  This proves the mapping without asking
   the user to tap 26 keys one by one. */
#include <stdio.h>
#include <stdint.h>
#include <xkbcommon/xkbcommon.h>

static const uint32_t evdev_alpha[26] = {
       30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50,
       49, 24, 25, 16, 19, 31, 20, 22, 47, 17, 45, 21, 44
};

static uint32_t char_keycode(char c) {
    if (c >= 'a' && c <= 'z') return evdev_alpha[c - 'a'];
    if (c >= 'A' && c <= 'Z') return evdev_alpha[c - 'A'];
    if (c >= '1' && c <= '9') return 2 + (c - '1');
    if (c == '0') return 11;
    if (c == '-') return 12;
    if (c == '=') return 13;
    if (c == '[') return 26;
    if (c == ']') return 27;
    if (c == '\\') return 43;
    if (c == ';') return 39;
    if (c == '\'') return 40;
    if (c == '`') return 41;
    if (c == ',') return 51;
    if (c == '.') return 52;
    if (c == '/') return 53;
    if (c == ' ') return 57;
    if (c == '\n') return 28;
    if (c == '~') return 41;
    if (c == '|') return 43;
    if (c == '!') return 2;
    if (c == '@') return 3;
    if (c == '#') return 4;
    if (c == '$') return 5;
    if (c == '%') return 6;
    if (c == '^') return 7;
    if (c == '&') return 8;
    if (c == '*') return 9;
    if (c == '(') return 10;
    if (c == ')') return 11;
    if (c == '_') return 12;
    if (c == '+') return 13;
    if (c == '{') return 26;
    if (c == '}') return 27;
    if (c == ':') return 39;
    if (c == '"') return 40;
    if (c == '<') return 51;
    if (c == '>') return 52;
    if (c == '?') return 53;
    return 0;
}

static int check(struct xkb_keymap *km, char want, int level, const char *tag) {
    uint32_t code = char_keycode(want);
    const xkb_keysym_t *syms = NULL;
    char name[40] = "?";
    int ok = 0;
    /* xkbcommon keycodes are evdev keycodes + 8; the compositor applies the
       same offset when it turns our injected key into a keysym. */
    int n = xkb_keymap_key_get_syms_by_level(km, code + 8, 0, level, &syms);
    if (n > 0) {
        xkb_keysym_get_name(syms[0], name, sizeof name);
        unsigned int expect = (unsigned char)want;
        if (level == 1 && want >= 'a' && want <= 'z') expect = (unsigned int)(want - 32);
        if (want == '\n') expect = 0xff0du;   /* keysym Return */
        if ((unsigned int)syms[0] == expect) ok = 1;
    }
    printf("%-5s '%c' -> code %3u -> %-12s %s\n", tag, want, code, name,
           ok ? "OK" : "MISMATCH");
    return ok ? 0 : 1;
}

int main(void) {
    struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_keymap *km =
        xkb_keymap_new_from_names(ctx, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!km) { printf("no keymap\n"); return 2; }

    int bad = 0;
    for (char c = 'a'; c <= 'z'; c++) bad += check(km, c, 0, "lower");
    for (char c = 'a'; c <= 'z'; c++) bad += check(km, c, 1, "SHIFT");
    for (char c = '1'; c <= '9'; c++) bad += check(km, c, 0, "digit");
    bad += check(km, '0', 0, "digit");
    bad += check(km, '-', 0, "punct");
    bad += check(km, '=', 0, "punct");
    bad += check(km, '[', 0, "punct");
    bad += check(km, ']', 0, "punct");
    bad += check(km, '\\', 0, "punct");
    bad += check(km, ';', 0, "punct");
    bad += check(km, '\'', 0, "punct");
    bad += check(km, ',', 0, "punct");
    bad += check(km, '.', 0, "punct");
    bad += check(km, '/', 0, "punct");
    bad += check(km, ' ', 0, "space");
    bad += check(km, '\n', 0, "enter");

    /* shifted symbols: glyph lives on level 1 of the unshifted key */
    const char *sym = "~!@#$%^&*()_+{}|:\"<>?";
    for (const char *p2 = sym; *p2; p2++) bad += check(km, *p2, 1, "shift-sym");

    /* navigation / control keys must resolve to their named keysyms */
    struct { uint32_t code; unsigned int sym; const char *tag; } named[] = {
        {103, 0xff52u, "Up"},   {108, 0xff54u, "Down"},
        {105, 0xff51u, "Left"}, {106, 0xff53u, "Right"},
        {1,   0xff1bu, "Escape"}, {15, 0xff09u, "Tab"},
        {14,  0xff08u, "BackSpace"}, {29, 0xffe3u, "LeftCtrl"}
    };
    for (unsigned i = 0; i < sizeof(named)/sizeof(named[0]); i++) {
        const xkb_keysym_t *sy = NULL;
        char nm[40] = "?";
        int ok = 0;
        if (xkb_keymap_key_get_syms_by_level(km, named[i].code + 8, 0, 0, &sy) > 0) {
            xkb_keysym_get_name(sy[0], nm, sizeof nm);
            if ((unsigned int)sy[0] == named[i].sym) ok = 1;
        }
        printf("%-10s code %3u -> %-12s %s\n", named[i].tag, named[i].code, nm, ok ? "OK" : "MISMATCH");
        if (!ok) bad++;
    }

    printf("\n%s (%d mismatch)\n", bad ? "FAIL" : "ALL OK", bad);
    return bad ? 1 : 0;
}
