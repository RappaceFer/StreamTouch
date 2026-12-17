package com.limelight.wowtouch;

/**
 * Streaming Touch : les caractères de chaque touche du clavier à l'écran avec Maj et avec AltGr, pour chaque disposition.
 * Mêmes rangées et même ordre que Disposition (chiffres 13, rangée Q 12, rangée A 12, rangée Z 11).
 * null : rien de spécial (lettre : la touche elle-même ; AltGr : rien sur cette touche).
 * Le jeu tourne avec un clavier américain : ces caractères sont tapés tels quels par le clavier, pas par position.
 */
final class Niveaux {
    private Niveaux() {}

    private static final String N = null;

    /** Rangée r (0 chiffres, 1 Q, 2 A, 3 Z), touche i : le caractère avec Maj, ou null. */
    static String maj(Disposition d, int r, int i) { return pick(majuscules(d), r, i); }

    /** Rangée r, touche i : le caractère avec AltGr, ou null. */
    static String altgr(Disposition d, int r, int i) { return pick(altgr(d), r, i); }

    private static String pick(String[][] t, int r, int i) {
        if (t == null || r < 0 || r >= t.length || t[r] == null || i < 0 || i >= t[r].length) return null;
        return t[r][i];
    }

    private static String[][] majuscules(Disposition d) {
        switch (d) {
            case CH_FR: return new String[][]{
                    {"°", "+", "\"", "*", "ç", "%", "&", "/", "(", ")", "=", "?", "`"},
                    {N, N, N, N, N, N, N, N, N, N, "ü", "!"},
                    {N, N, N, N, N, N, N, N, N, "ö", "ä", "£"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case CH_DE: return new String[][]{
                    {"°", "+", "\"", "*", "ç", "%", "&", "/", "(", ")", "=", "?", "`"},
                    {N, N, N, N, N, N, N, N, N, N, "è", "!"},
                    {N, N, N, N, N, N, N, N, N, "é", "à", "£"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case FR: return new String[][]{
                    {N, "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "°", "+"},
                    {N, N, N, N, N, N, N, N, N, N, "¨", "£"},
                    {N, N, N, N, N, N, N, N, N, N, "%", "µ"},
                    {">", N, N, N, N, N, N, "?", ".", "/", "§"}};
            case BE: return new String[][]{
                    {"³", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "°", "_"},
                    {N, N, N, N, N, N, N, N, N, N, "¨", "*"},
                    {N, N, N, N, N, N, N, N, N, N, "%", "£"},
                    {">", N, N, N, N, N, N, "?", ".", "/", "+"}};
            case DE: return new String[][]{
                    {"°", "!", "\"", "§", "$", "%", "&", "/", "(", ")", "=", "?", "`"},
                    {N, N, N, N, N, N, N, N, N, N, "Ü", "*"},
                    {N, N, N, N, N, N, N, N, N, "Ö", "Ä", "'"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case US: return new String[][]{
                    {"~", "!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "_", "+"},
                    {N, N, N, N, N, N, N, N, N, N, "{", "}"},
                    {N, N, N, N, N, N, N, N, N, ":", "\"", "|"},
                    {"|", N, N, N, N, N, N, N, "<", ">", "?"}};
            case UK: return new String[][]{
                    {"¬", "!", "\"", "£", "$", "%", "^", "&", "*", "(", ")", "_", "+"},
                    {N, N, N, N, N, N, N, N, N, N, "{", "}"},
                    {N, N, N, N, N, N, N, N, N, ":", "@", "~"},
                    {"|", N, N, N, N, N, N, N, "<", ">", "?"}};
            case ES: return new String[][]{
                    {"ª", "!", "\"", "·", "$", "%", "&", "/", "(", ")", "=", "?", "¿"},
                    {N, N, N, N, N, N, N, N, N, N, "^", "*"},
                    {N, N, N, N, N, N, N, N, N, "Ñ", "¨", "Ç"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case IT: return new String[][]{
                    {"|", "!", "\"", "£", "$", "%", "&", "/", "(", ")", "=", "?", "^"},
                    {N, N, N, N, N, N, N, N, N, N, "é", "*"},
                    {N, N, N, N, N, N, N, N, N, "ç", "°", "§"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case PT: return new String[][]{
                    {"|", "!", "\"", "#", "$", "%", "&", "/", "(", ")", "=", "?", "»"},
                    {N, N, N, N, N, N, N, N, N, N, "*", "`"},
                    {N, N, N, N, N, N, N, N, N, "Ç", "ª", "^"},
                    {">", N, N, N, N, N, N, N, ";", ":", "_"}};
            case BR: return new String[][]{
                    {"\"", "!", "@", "#", "$", "%", "¨", "&", "*", "(", ")", "_", "+"},
                    {N, N, N, N, N, N, N, N, N, N, "`", "{"},
                    {N, N, N, N, N, N, N, N, N, "Ç", "^", "}"},
                    {"|", N, N, N, N, N, N, N, "<", ">", ":"}};
            default: return null;
        }
    }

    private static String[][] altgr(Disposition d) {
        switch (d) {
            case CH_FR: case CH_DE: return new String[][]{
                    {N, "¦", "@", "#", "°", "§", "¬", "|", "¢", N, N, "´", "~"},
                    {N, N, "€", N, N, N, N, N, N, N, "[", "]"},
                    {N, N, N, N, N, N, N, N, N, N, "{", "}"},
                    {"\\", N, N, N, N, N, N, N, N, N, N}};
            case FR: return new String[][]{
                    {N, N, "~", "#", "{", "[", "|", "`", "\\", "^", "@", "]", "}"},
                    {N, N, "€", N, N, N, N, N, N, N, N, "¤"},
                    {N, N, N, N, N, N, N, N, N, N, N, N},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            case BE: return new String[][]{
                    {N, "|", "@", "#", N, N, "^", N, N, "{", "}", N, N},
                    {N, N, "€", N, N, N, N, N, N, N, "[", "]"},
                    {N, N, N, N, N, N, N, N, N, N, "´", "`"},
                    {"\\", N, N, N, N, N, N, N, N, N, "~"}};
            case DE: return new String[][]{
                    {N, N, "²", "³", N, N, N, "{", "[", "]", "}", "\\", N},
                    {"@", N, "€", N, N, N, N, N, N, N, N, "~"},
                    {N, N, N, N, N, N, N, N, N, N, N, N},
                    {"|", N, N, N, N, N, N, "µ", N, N, N}};
            case UK: return new String[][]{
                    {"¦", N, N, N, "€", N, N, N, N, N, N, N, N},
                    {N, N, "é", N, N, N, "ú", "í", "ó", N, N, N},
                    {"á", N, N, N, N, N, N, N, N, N, N, N},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            case ES: return new String[][]{
                    {"\\", "|", "@", "#", "~", "€", "¬", N, N, N, N, N, N},
                    {N, N, "€", N, N, N, N, N, N, N, "[", "]"},
                    {N, N, N, N, N, N, N, N, N, N, "{", "}"},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            case IT: return new String[][]{
                    {N, N, N, N, N, "€", N, N, N, N, N, N, N},
                    {N, N, "€", N, N, N, N, N, N, N, "[", "]"},
                    {N, N, N, N, N, N, N, N, N, "@", "#", N},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            case PT: return new String[][]{
                    {N, N, "@", "£", "§", "€", N, "{", "[", "]", "}", N, N},
                    {N, N, "€", N, N, N, N, N, N, N, N, N},
                    {N, N, N, N, N, N, N, N, N, N, N, N},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            case BR: return new String[][]{
                    {N, "¹", "²", "³", "£", "¢", "¬", N, N, N, N, N, "§"},
                    {N, N, "€", N, N, N, N, N, N, N, N, "ª"},
                    {N, N, N, N, N, N, N, N, N, N, N, "º"},
                    {N, N, N, N, N, N, N, N, N, N, N}};
            default: return null;
        }
    }
}
