package com.limelight.wowtouch;

import android.content.Context;
import android.graphics.SurfaceTexture;
import android.opengl.EGL14;
import android.opengl.EGLConfig;
import android.opengl.EGLContext;
import android.opengl.EGLDisplay;
import android.opengl.EGLExt;
import android.opengl.EGLSurface;
import android.opengl.GLES11Ext;
import android.opengl.GLES20;
import android.os.Handler;
import android.os.HandlerThread;
import android.preference.PreferenceManager;
import android.util.Log;
import android.view.Surface;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Streaming Touch, Made in Rappace : le filtre d'image, appliqué par le téléphone (le PC et le jeu n'en savent rien).
 *
 * Sans filtre, le décodeur vidéo écrit directement sur l'écran. Avec un filtre, il écrit dans une texture ; à chaque
 * image, la puce graphique du téléphone la relit à travers un petit programme (anti-bandes, netteté, vibrance,
 * contraste, chaleur, vignette) et l'envoie à l'écran. Si le stream est plus petit que l'écran, une deuxième passe
 * l'agrandit avec la Super Résolution Snapdragon (SGSR de Qualcomm, licence BSD 3 clauses). Tout se passe sur un fil à
 * part. Si quoi que ce soit échoue au démarrage, on renvoie null et l'appli garde l'affichage direct d'origine.
 */
public final class FiltreVideo {
    private static final String TAG = "StreamTouchFiltre";
    private static final String CLE = "touch_filtre";

    /**
     * Les ambiances : {vibrance, saturation, contraste, luminosité, gamma, chaleur, netteté, vignette, anti-bandes,
     * lignes rétro, contours dessinés}. PERSO prend ses valeurs dans les réglages du joueur.
     */
    public enum Ambiance {
        AUCUN("aucun", "Aucun", "None", 0f, 1f, 1f, 0f, 1f, 0f, 0f, 0f, 0f, 0f, 0f),
        // 1.3.1 : plus lumineux (ombres relevées, gamma), couleurs plus riches, sans vignette.
        DIVIN("divin", "Divin", "Divine", .7f, 1.1f, 1.08f, .015f, .92f, .05f, 1f, 0f, 1f, 0f, 0f),
        // 1.1.17 : « IA maximum » retirée (aspect peinture) : ceux qui l'avaient passent sur Divin (voir de()).
        NET("net", "Net", "Sharp", .5f, 1.08f, 1.06f, .015f, .92f, .05f, 1f, 0f, 1f, 0f, 0f),
        // 1.1.18 (repris d'Azeroth Pocket) : Féerique et Sombre.
        FEERIQUE("feerique", "Féerique", "Fairytale", .3f, 1.15f, 1f, .02f, .87f, .08f, .3f, 0f, 1f, 0f, 0f),
        SOMBRE("sombre", "Sombre", "Dark", 0f, .94f, 1.14f, 0f, .95f, 0f, .5f, 0f, 1f, 0f, 0f),
        ECLATANT("eclatant", "Éclatant", "Vivid", .55f, 1.08f, 1.06f, .01f, .96f, .06f, .55f, 0f, 1f, 0f, 0f),
        CINEMA("cinema", "Cinéma", "Cinema", .3f, 1f, 1.08f, .01f, .95f, .25f, .45f, .22f, 1f, 0f, 0f),
        COMPETITIF("competitif", "Compétitif", "Competitive", .25f, 1.04f, 1.12f, .03f, .82f, 0f, .85f, 0f, 1f, 0f, 0f),
        NETTETE("nettete", "Netteté pure", "Pure sharp", 0f, 1f, 1f, 0f, 1f, 0f, 1f, 0f, 1f, 0f, 0f),
        FILMIQUE("filmique", "Filmique", "Filmic", .1f, .9f, 1.05f, -.005f, 1.04f, .35f, .3f, .3f, 1f, 0f, 0f),
        ARCADE("arcade", "Arcade", "Arcade", .75f, 1.2f, 1.15f, .02f, .95f, .05f, .6f, 0f, 1f, 0f, 0f),
        RETRO("retro", "Rétro CRT", "Retro CRT", .3f, 1.05f, 1.1f, .03f, .95f, .1f, .3f, .35f, 0f, 1f, 0f),
        DESSIN("dessin", "Dessin animé", "Cartoon", .5f, 1.15f, 1.1f, .02f, .95f, 0f, .3f, 0f, 1f, 0f, 1f),
        PERSO("perso", "Personnalisé", "Custom", .5f, 1.08f, 1.06f, .015f, .92f, .05f, 1f, 0f, 1f, 0f, 0f);

        final String cle, fr, en;
        final float[] reglages;
        Ambiance(String cle, String fr, String en, float... reglages) { this.cle = cle; this.fr = fr; this.en = en; this.reglages = reglages; }

        public Ambiance suivante() { return values()[(ordinal() + 1) % values().length]; }

        public String nom(Context c) {
            return Traduction.texte(c, fr, en);
        }

        static Ambiance de(String cle) {
            if ("ia".equals(cle)) return DIVIN;
            for (Ambiance a : values()) if (a.cle.equals(cle)) return a;
            return AUCUN;
        }
    }

    private static final String CLE_PERSO = "touch_filtre_perso";

    /** Les valeurs du réglage personnalisé (11 nombres), ou celles de « Net » au départ. */
    public static float[] perso(Context c) {
        String s = PreferenceManager.getDefaultSharedPreferences(c).getString(CLE_PERSO, null);
        float[] v = Ambiance.NET.reglages.clone();
        if (s != null) {
            String[] morceaux = s.split(",");
            for (int i = 0; i < Math.min(v.length, morceaux.length); i++) {
                try { v[i] = Float.parseFloat(morceaux[i]); } catch (NumberFormatException ignore) {}
            }
        }
        return v;
    }

    /** Enregistre le réglage personnalisé (null = repartir de « Net ») et l'applique s'il est affiché. */
    public static void reglerPerso(Context c, float[] v) {
        StringBuilder s = new StringBuilder();
        if (v != null) for (int i = 0; i < v.length; i++) s.append(i == 0 ? "" : ",").append(v[i]);
        PreferenceManager.getDefaultSharedPreferences(c).edit().putString(CLE_PERSO, v == null ? null : s.toString()).apply();
        FiltreVideo f = actif;
        if (f != null && ambiance(c) == Ambiance.PERSO) f.reglages = perso(c);
    }

    static float[] valeurs(Context c, Ambiance a) { return a == Ambiance.PERSO ? perso(c) : a.reglages; }

    /** 1.1.18 : lissage des bords, 0 = aucun (d'origine), 1 = FXAA. */
    public static int lissage(Context c) {
        return Math.max(0, Math.min(1, PreferenceManager.getDefaultSharedPreferences(c).getInt("st_lissage_bords", 0)));
    }
    public static void lissage(Context c, int v) {
        PreferenceManager.getDefaultSharedPreferences(c).edit().putInt("st_lissage_bords", v).apply();
    }
    private volatile float bords;
    private int uBords;

    private static volatile FiltreVideo actif;

    public static Ambiance ambiance(Context c) {
        android.content.SharedPreferences p = PreferenceManager.getDefaultSharedPreferences(c);
        // 1.2.8 : la nouvelle ambiance « Divin » est mise une fois (on peut en changer ensuite).
        if (!p.getBoolean("touch_filtre_divin_v1", false)) {
            p.edit().putBoolean("touch_filtre_divin_v1", true).putString(CLE, "divin").apply();
            return Ambiance.DIVIN;
        }
        return Ambiance.de(p.getString(CLE, "aucun"));
    }

    /** Enregistre l'ambiance et l'applique tout de suite si le filtre tourne. Rend false s'il faut relancer le stream. */
    public static boolean choisir(Context c, Ambiance a) {
        PreferenceManager.getDefaultSharedPreferences(c).edit().putString(CLE, a.cle).apply();
        FiltreVideo f = actif;
        if (f == null) return a == Ambiance.AUCUN && lissage(c) == 0;
        f.bords = lissage(c);
        f.reglages = valeurs(c, a);
        f.magie = magie(a);
        return true;
    }

    static float magie(Ambiance a) { return a == Ambiance.DIVIN ? 1f : 0f; }

    /**
     * Démarre le filtre vers l'écran donné, si une ambiance est choisie. Rend null sans ambiance ou en cas d'échec :
     * le décodeur écrit alors directement sur l'écran, comme avant.
     */
    /** Le mode IA est choisi : le stream doit partir en demi-définition (à la prochaine connexion). */
    public static boolean modeIA(Context c) { return false; } // 1.1.17 : plus de mode IA, pleine définition

    public static FiltreVideo demarrer(Context c, Surface ecran, int largeur, int hauteur, boolean agrandir) {
        Ambiance a = ambiance(c);
        // agrandir : le stream est plus petit que l'écran, la Super Résolution sert même sans ambiance.
        if ((a == Ambiance.AUCUN && !agrandir && lissage(c) == 0) || ecran == null || !ecran.isValid() || largeur <= 0 || hauteur <= 0) {
            return null;
        }
        FiltreVideo f = new FiltreVideo(valeurs(c, a), largeur, hauteur);
        f.magie = magie(a);
        f.bords = lissage(c);
        f.appli = c.getApplicationContext();
        if (!f.lancer(ecran)) {
            f.arreter();
            return null;
        }
        actif = f;
        return f;
    }

    /**
     * En cours de stream : prépare le filtre sans l'écran (le décodeur l'occupe encore). Le décodeur bascule ensuite
     * vers entree(), puis brancher() fait prendre l'écran au filtre. Rend null sans ambiance ou en cas d'échec.
     */
    public static FiltreVideo sansEcran(Context c, int largeur, int hauteur) {
        Ambiance a = ambiance(c);
        if ((a == Ambiance.AUCUN && lissage(c) == 0) || largeur <= 0 || hauteur <= 0) return null;
        FiltreVideo f = new FiltreVideo(valeurs(c, a), largeur, hauteur);
        f.magie = magie(a);
        f.bords = lissage(c);
        f.appli = c.getApplicationContext();
        if (!f.lancer(null)) {
            f.arreter();
            return null;
        }
        actif = f;
        return f;
    }

    /** Pourquoi le filtre n'a pas pu démarrer la dernière fois (affiché dans la bannière). */
    public static String derniereErreur() { return erreur; }

    /** « 1920×886 → 2576×1189 » quand la Super Résolution agrandit l'image en ce moment, sinon null. */
    public static String superResolution() {
        FiltreVideo f = actif;
        return f != null ? f.etatSR : null;
    }

    private static volatile String erreur = "?";

    // ------------------------------------------------------------------------------------------------ Le programme

    // Passe 1, à la taille du stream : anti-bandes (dans les zones presque unies comme le brouillard et le ciel, on
    // moyenne avec 4 points pris au hasard à 16-64 px, puis un grain très fin casse les marches), netteté adaptative
    // (façon « contrast adaptive sharpening », coupée dans les zones lissées), puis couleurs et vignette.
    private static final String SOMMETS =
            "attribute vec4 aPos;\n" +
            "attribute vec4 aTex;\n" +
            "uniform mat4 uTexMat;\n" +
            "varying vec2 vUv;\n" +
            "varying vec2 vEcran;\n" +
            "void main() {\n" +
            "  gl_Position = aPos;\n" +
            "  vEcran = aTex.xy;\n" +
            "  vUv = (uTexMat * aTex).xy;\n" +
            "}\n";

    private static final String PIXELS =
            "#extension GL_OES_EGL_image_external : require\n" +
            "#ifdef GL_FRAGMENT_PRECISION_HIGH\n" +
            "  precision highp float;\n" +
            "#else\n" +
            "  precision mediump float;\n" +
            "#endif\n" +
            "uniform samplerExternalOES uImage;\n" +
            "uniform vec2 uPas;\n" +
            "uniform float uGrain;\n" +
            "uniform float uVibrance, uSaturation, uContraste, uLumiere, uGamma, uChaleur, uNettete, uVignette, uLissage, uLignes, uContours;\n" +
            "uniform float uMagie;\n" +
            "uniform float uClarte;\n" +
            "uniform float uBords;\n" +
            "uniform sampler2D uMoy;\n" +
            "uniform sampler2D uEclat;\n" +
            "uniform float uBiais;\n" +
            "varying vec2 vEcran;\n" +
            "varying vec2 vUv;\n" +
            "const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);\n" +
            "float hasard(vec2 p) {\n" +
            "  vec3 q = fract(vec3(p.xyx) * 0.1031);\n" +
            "  q += dot(q, q.yzx + 33.33);\n" +
            "  return fract((q.x + q.y) * q.z);\n" +
            "}\n" +
            "vec3 T(vec2 o) { return texture2D(uImage, vUv + o * uPas).rgb; }\n" +
            "float poids(vec3 n, vec3 e, float s) { vec3 d = n - e; return exp(-dot(d, d) * s); }\n" +
            "void main() {\n" +
            "  vec3 a = T(vec2(-1.0, -1.0)), b = T(vec2(0.0, -1.0)), cc = T(vec2(1.0, -1.0));\n" +
            "  vec3 d = T(vec2(-1.0, 0.0)),  e = T(vec2(0.0, 0.0)),  f = T(vec2(1.0, 0.0));\n" +
            "  vec3 g = T(vec2(-1.0, 1.0)),  h = T(vec2(0.0, 1.0)),  i = T(vec2(1.0, 1.0));\n" +
            "  // 0. (1.1.18) Lissage des bords (FXAA) : la couleur est prise le long du bord, seulement là où il y en a un.\n" +
            "  float lisse = 0.0;\n" +
            "  if (uBords > 0.0) {\n" +
            "    float no = dot(a, LUMA), ne = dot(cc, LUMA), so = dot(g, LUMA), se = dot(i, LUMA), ce = dot(e, LUMA);\n" +
            "    float bas = min(ce, min(min(no, ne), min(so, se))), haut = max(ce, max(max(no, ne), max(so, se)));\n" +
            "    if (haut - bas > max(0.05, haut * 0.12)) {\n" +
            "      vec2 sens = vec2((so + se) - (no + ne), (no + so) - (ne + se));\n" +
            "      float inv = 1.0 / (min(abs(sens.x), abs(sens.y)) + max((no + ne + so + se) * 0.03125, 0.0078125));\n" +
            "      sens = clamp(sens * inv, -8.0, 8.0);\n" +
            "      vec3 pres = 0.5 * (T(sens * -0.1666667) + T(sens * 0.1666667));\n" +
            "      vec3 loin = pres * 0.5 + 0.25 * (T(sens * -0.5) + T(sens * 0.5));\n" +
            "      float ll = dot(loin, LUMA);\n" +
            "      e = (ll < bas || ll > haut) ? pres : loin;\n" +
            "      lisse = 1.0;\n" +
            "    }\n" +
            "  }\n" +
            "  vec3 c = e;\n" +
            "  // 1. Anti-artefacts : la compression vidéo laisse des petits blocs et un « fourmillement » autour des bords.\n" +
            "  //    Moyenne pondérée des 9 voisins, mais seulement avec ceux qui ont presque la même couleur (les vrais\n" +
            "  //    contours ne sont jamais adoucis).\n" +
            "  if (uLissage > 0.0) {\n" +
            "    float s = 1.0 / (2.0 * (5.0 / 255.0) * (5.0 / 255.0));\n" +
            "    float wa = poids(a, e, s), wb = poids(b, e, s), wc = poids(cc, e, s), wd = poids(d, e, s);\n" +
            "    float wf = poids(f, e, s), wg = poids(g, e, s), wh = poids(h, e, s), wi = poids(i, e, s);\n" +
            "    vec3 somme = e + a * wa + b * wb + cc * wc + d * wd + f * wf + g * wg + h * wh + i * wi;\n" +
            "    float total = 1.0 + wa + wb + wc + wd + wf + wg + wh + wi;\n" +
            "    c = mix(e, somme / total, 0.85 * uLissage);\n" +
            "  }\n" +
            "  // 2. Anti-bandes : dans les dégradés presque unis (ciel, brouillard, eau), moyenne avec 4 points lointains\n" +
            "  //    pris au hasard, ce qui efface les marches d'escalier de la compression.\n" +
            "  float plat = 0.0;\n" +
            "  if (uLissage > 0.0) {\n" +
            "    float angle = hasard(gl_FragCoord.xy) * 6.2831853;\n" +
            "    vec2 r = vec2(cos(angle), sin(angle)) * (12.0 + 40.0 * hasard(gl_FragCoord.yx + vec2(5.0, 3.0)));\n" +
            "    vec2 r2 = vec2(-r.y, r.x);\n" +
            "    vec3 m1 = T(r), m2 = T(-r), m3 = T(r2), m4 = T(-r2);\n" +
            "    vec3 ecart = max(max(abs(m1 - c), abs(m2 - c)), max(abs(m3 - c), abs(m4 - c)));\n" +
            "    plat = (1.0 - smoothstep(1.5 / 255.0, 5.0 / 255.0, max(ecart.r, max(ecart.g, ecart.b)))) * uLissage;\n" +
            "    c = mix(c, (c + m1 + m2 + m3 + m4) * 0.2, plat);\n" +
            "  }\n" +
            "  // 3. Netteté adaptative complète (AMD FidelityFX CAS, 3x3) : renforce les détails fins sans halos\n" +
            "  //    ni bruit, coupée dans les zones lissées.\n" +
            "  if (uNettete > 0.0) {\n" +
            "    vec3 mn = min(min(min(d, e), min(f, b)), h);\n" +
            "    vec3 mn2 = min(mn, min(min(a, cc), min(g, i)));\n" +
            "    mn += mn2;\n" +
            "    vec3 mx = max(max(max(d, e), max(f, b)), h);\n" +
            "    vec3 mx2 = max(mx, max(max(a, cc), max(g, i)));\n" +
            "    mx += mx2;\n" +
            "    vec3 amp = sqrt(clamp(min(mn, 2.0 - mx) / max(mx, 0.0001), 0.0, 1.0));\n" +
            "    float pic = -1.0 / mix(8.0, 4.6, clamp(uNettete, 0.0, 1.0));\n" +
            "    vec3 w = amp * pic * (1.0 - 0.8 * plat) * (1.0 - 0.7 * lisse);\n" +
            "    c = clamp((c + (b + d + f + h) * w) / (1.0 + 4.0 * w), 0.0, 1.0);\n" +
            "  }\n" +
            "  if (uContours > 0.0) {\n" +
            "    float ln = dot(h, LUMA), ls = dot(b, LUMA), le = dot(f, LUMA), lo = dot(d, LUMA);\n" +
            "    float bord = smoothstep(0.06, 0.2, length(vec2(le - lo, ln - ls)));\n" +
            "    c = mix(c, floor(c * 5.0 + 0.5) / 5.0, 0.55 * uContours);\n" +
            "    c *= 1.0 - 0.85 * bord * uContours;\n" +
            "  }\n" +
            "  // 3 bis (1.3.2, Divin) : clarté, le contraste local des moyens détails (relief des feuillages, pierres,\n" +
            "  //    armures), plus fort dans les tons moyens, coupé dans les zones lissées ; puis exposition automatique :\n" +
            "  //    une scène sombre (forêt, nuit, donjon) est éclaircie en douceur, une scène claire ne bouge pas.\n" +
            "  if (uMagie > 0.0) {\n" +
            "    float l0 = dot(c, LUMA);\n" +
            "    float lb = dot(T(vec2(4.0, 0.0)), LUMA) + dot(T(vec2(-4.0, 0.0)), LUMA) + dot(T(vec2(0.0, 4.0)), LUMA)\n" +
            "      + dot(T(vec2(0.0, -4.0)), LUMA) + dot(T(vec2(3.0, 3.0)), LUMA) + dot(T(vec2(-3.0, 3.0)), LUMA)\n" +
            "      + dot(T(vec2(3.0, -3.0)), LUMA) + dot(T(vec2(-3.0, -3.0)), LUMA);\n" +
            "    lb *= 0.125;\n" +
            "    float mil = 1.0 - abs(l0 * 2.0 - 1.0);\n" +
            "    float lf = (dot(T(vec2(2.0, 0.0)), LUMA) + dot(T(vec2(-2.0, 0.0)), LUMA) + dot(T(vec2(0.0, 2.0)), LUMA)\n" +
            "      + dot(T(vec2(0.0, -2.0)), LUMA)) * 0.25;\n" +
            "    float det = clamp(l0 - lb, -0.08, 0.08) * 0.75 + clamp(l0 - lf, -0.05, 0.05) * 0.45;\n" +
            "    c += det * (1.0 - plat) * uMagie * uClarte * (0.5 + 0.5 * mil);\n" +
            "    float moy = texture2D(uMoy, vec2(0.5), 12.0).r;\n" +
            "    float gain = pow(clamp(0.32 / max(moy, 0.02), 1.0, 1.8), 0.6);\n" +
            "    float lc = dot(c, LUMA);\n" +
            "    c *= mix(1.0, gain, uMagie * (1.0 - smoothstep(0.45, 0.85, lc)));\n" +
            "  }\n" +
            "  // 4. Couleurs : contraste en courbe douce (pas de blancs ni de noirs écrasés), gamma, chaleur, saturation,\n" +
            "  //    vibrance (pousse surtout les couleurs ternes, épargne les peaux et les couleurs déjà vives).\n" +
            "  if (abs(uContraste - 1.0) + abs(uLumiere) > 0.0005) {\n" +
            "  vec3 k = (c - 0.35) * uContraste + 0.35 + uLumiere;\n" +
            "  // Épaule douce au-dessus de 0,8 (les lumières gardent leurs détails), pied doux sous 0,05.\n" +
            "  vec3 x = max(k - 0.8, 0.0);\n" +
            "  k = k - x + 0.2 * (1.0 - exp(-x / 0.2));\n" +
            "  vec3 y = max(0.05 - k, 0.0);\n" +
            "  c = k + y - 0.05 * (1.0 - exp(-y / 0.05));\n" +
            "  }\n" +
            "  c = pow(clamp(c, 0.0, 1.0), vec3(uGamma));\n" +
            "  c *= vec3(1.0 + 0.08 * uChaleur, 1.0 + 0.015 * uChaleur, 1.0 - 0.08 * uChaleur);\n" +
            "  float l = dot(c, LUMA);\n" +
            "  c = mix(vec3(l), c, uSaturation);\n" +
            "  float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));\n" +
            "  l = dot(c, LUMA);\n" +
            "  c = mix(vec3(l), c, 1.0 + uVibrance * (1.0 - sat) * (1.0 - sat));\n" +
            "  if (uMagie > 0.0) {\n" +
            "    float lu = dot(c, LUMA);\n" +
            "    c = mix(vec3(lu), c, 1.0 + 0.28 * uMagie * (1.0 - smoothstep(0.05, 0.35, lu)));\n" +
            "    float bleu = smoothstep(0.02, 0.15, c.b - max(c.r, c.g)) * smoothstep(0.25, 0.6, lu);\n" +
            "    c = mix(c, c * vec3(0.9, 0.97, 1.1), 0.65 * bleu * uMagie);\n" +
            "    vec3 h1 = texture2D(uEclat, vEcran, uBiais + 1.5).rgb;\n" +
            "    vec3 h2 = texture2D(uEclat, vEcran, uBiais + 3.0).rgb;\n" +
            "    vec3 h3 = texture2D(uEclat, vEcran, uBiais + 4.5).rgb;\n" +
            "    vec3 fond = texture2D(uEclat, vEcran, uBiais + 6.5).rgb;\n" +
            "    vec3 halo = max(h1 * 0.45 + h2 * 0.35 + h3 * 0.3 - fond * 1.1, 0.0);\n" +
            "    halo *= 1.0 - smoothstep(0.55, 0.9, dot(c, LUMA));\n" +
            "    c = 1.0 - (1.0 - clamp(c, 0.0, 1.0)) * (1.0 - clamp(halo * 0.55 * uMagie, 0.0, 1.0));\n" +
            "  }\n" +
            "  vec2 v = vUv - 0.5;\n" +
            "  c *= 1.0 - uVignette * dot(v, v) * 1.4;\n" +
            "  if (uLignes > 0.0) {\n" +
            "    float ligne = 0.5 + 0.5 * cos(gl_FragCoord.y * 3.14159265);\n" +
            "    c *= 1.0 - 0.3 * uLignes * ligne;\n" +
            "    float m = mod(gl_FragCoord.x, 3.0);\n" +
            "    vec3 masque = m < 1.0 ? vec3(1.0, 0.9, 0.9) : (m < 2.0 ? vec3(0.9, 1.0, 0.9) : vec3(0.9, 0.9, 1.0));\n" +
            "    c *= mix(vec3(1.0), masque, uLignes);\n" +
            "    c *= 1.0 + 0.12 * uLignes;\n" +
            "  }\n" +
            "  // 5. Grain triangulaire invisible (1 pas de couleur de l'écran) : plus aucune bande à l'affichage.\n" +
            "  float t = hasard(gl_FragCoord.xy + vec2(17.0, 41.0)) + hasard(gl_FragCoord.yx + vec2(3.7, 91.1)) - 1.0;\n" +
            "  c += t * uGrain;\n" +
            "  gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0);\n" +
            "}\n";

    // Passe 2, à la taille de l'écran (seulement si le stream est plus petit que l'écran) : Snapdragon Game Super
    // Resolution 1 de Qualcomm (licence BSD 3 clauses, texte complet dans assets/wowtouch/licenses), mode RGBA.
    // Seul changement : sans « highp » dans les constructeurs (refusé par les pilotes stricts).
    private static final String SOMMETS_SR =
            "#version 310 es\n" +
            "in vec4 aPos;\n" +
            "in vec4 aTex;\n" +
            "out highp vec2 vTex;\n" +
            "void main() {\n" +
            "  gl_Position = aPos;\n" +
            "  vTex = aTex.xy;\n" +
            "}\n";

    private static final String PIXELS_SR =
            "#version 310 es\n" +
            "// Snapdragon(TM) Game Super Resolution 1, mode RGBA : Copyright (c) 2023-2025, Qualcomm Innovation Center, Inc.\n" +
            "// All rights reserved. SPDX-License-Identifier: BSD-3-Clause (assets/wowtouch/licenses/Snapdragon-GSR-BSD-3.txt)\n" +
            "precision highp float; precision highp int;\n" +
            "uniform highp vec4 uInfos;\n" +
            "uniform highp sampler2D uEntree;\n" +
            "uniform float uGrainSR;\n" +
            "uniform float uTranchant;\n" +
            "in highp vec2 vTex;\n" +
            "layout(location = 0) out vec4 sortie;\n" +
            "float fastLanczos2(float x) {\n" +
            "  float wA = x - 4.0;\n" +
            "  float wB = x * wA - wA;\n" +
            "  wA *= wA;\n" +
            "  return wB * wA;\n" +
            "}\n" +
            "vec2 weightY(float dx, float dy, float c, float std) {\n" +
            "  float x = ((dx * dx) + (dy * dy)) * 0.55 + clamp(abs(c) * std, 0.0, 1.0);\n" +
            "  float w = fastLanczos2(x);\n" +
            "  return vec2(w, w * c);\n" +
            "}\n" +
            "void main() {\n" +
            "  vec4 color;\n" +
            "  color.xyz = textureLod(uEntree, vTex, 0.0).xyz;\n" +
            "  highp vec2 imgCoord = vTex * uInfos.zw + vec2(-0.5, 0.5);\n" +
            "  highp vec2 imgCoordPixel = floor(imgCoord);\n" +
            "  highp vec2 coord = imgCoordPixel * uInfos.xy;\n" +
            "  vec2 pl = imgCoord - imgCoordPixel;\n" +
            "  vec4 left = textureGather(uEntree, coord, 1);\n" +
            "  float edgeVote = abs(left.z - left.y) + abs(color.y - left.y) + abs(color.y - left.z);\n" +
            "  if (edgeVote > 8.0 / 255.0) {\n" +
            "    coord.x += uInfos.x;\n" +
            "    vec4 right = textureGather(uEntree, coord + vec2(uInfos.x, 0.0), 1);\n" +
            "    vec4 upDown;\n" +
            "    upDown.xy = textureGather(uEntree, coord + vec2(0.0, -uInfos.y), 1).wz;\n" +
            "    upDown.zw = textureGather(uEntree, coord + vec2(0.0, uInfos.y), 1).yx;\n" +
            "    float mean = (left.y + left.z + right.x + right.w) * 0.25;\n" +
            "    left = left - vec4(mean);\n" +
            "    right = right - vec4(mean);\n" +
            "    upDown = upDown - vec4(mean);\n" +
            "    color.w = color.y - mean;\n" +
            "    float sum = abs(left.x) + abs(left.y) + abs(left.z) + abs(left.w)\n" +
            "      + abs(right.x) + abs(right.y) + abs(right.z) + abs(right.w)\n" +
            "      + abs(upDown.x) + abs(upDown.y) + abs(upDown.z) + abs(upDown.w);\n" +
            "    float std = 2.181818 / sum;\n" +
            "    vec2 aWY = weightY(pl.x, pl.y + 1.0, upDown.x, std);\n" +
            "    aWY += weightY(pl.x - 1.0, pl.y + 1.0, upDown.y, std);\n" +
            "    aWY += weightY(pl.x - 1.0, pl.y - 2.0, upDown.z, std);\n" +
            "    aWY += weightY(pl.x, pl.y - 2.0, upDown.w, std);\n" +
            "    aWY += weightY(pl.x + 1.0, pl.y - 1.0, left.x, std);\n" +
            "    aWY += weightY(pl.x, pl.y - 1.0, left.y, std);\n" +
            "    aWY += weightY(pl.x, pl.y, left.z, std);\n" +
            "    aWY += weightY(pl.x + 1.0, pl.y, left.w, std);\n" +
            "    aWY += weightY(pl.x - 1.0, pl.y - 1.0, right.x, std);\n" +
            "    aWY += weightY(pl.x - 2.0, pl.y - 1.0, right.y, std);\n" +
            "    aWY += weightY(pl.x - 2.0, pl.y, right.z, std);\n" +
            "    aWY += weightY(pl.x - 1.0, pl.y, right.w, std);\n" +
            "    float finalY = aWY.y / aWY.x;\n" +
            "    float maxY = max(max(left.y, left.z), max(right.x, right.w));\n" +
            "    float minY = min(min(left.y, left.z), min(right.x, right.w));\n" +
            "    finalY = clamp(uTranchant * finalY, minY, maxY);\n" +
            "    float deltaY = clamp(finalY - color.w, -23.0 / 255.0, 23.0 / 255.0);\n" +
            "    color.xyz = clamp(color.xyz + deltaY, 0.0, 1.0);\n" +
            "  }\n" +
            "  float h1 = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453);\n" +
            "  float h2 = fract(sin(dot(gl_FragCoord.yx, vec2(39.3468, 11.135))) * 24634.6345);\n" +
            "  color.xyz += (h1 + h2 - 1.0) * uGrainSR;\n" +
            "  sortie = vec4(clamp(color.xyz, 0.0, 1.0), 1.0);\n" +
            "}\n";

    private static final String PIXELS_MOY =
            "#extension GL_OES_EGL_image_external : require\n" +
            "precision mediump float;\n" +
            "uniform samplerExternalOES uImage;\n" +
            "varying vec2 vUv;\n" +
            "void main() {\n" +
            "  float l = dot(texture2D(uImage, vUv).rgb, vec3(0.2126, 0.7152, 0.0722));\n" +
            "  gl_FragColor = vec4(l, l, l, 1.0);\n" +
            "}\n";

    private static final String PIXELS_ECLAT =
            "#extension GL_OES_EGL_image_external : require\n" +
            "precision mediump float;\n" +
            "uniform samplerExternalOES uImage;\n" +
            "varying vec2 vUv;\n" +
            "void main() {\n" +
            "  vec3 c = texture2D(uImage, vUv).rgb;\n" +
            "  float m = max(c.r, max(c.g, c.b));\n" +
            "  float s = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));\n" +
            "  gl_FragColor = vec4(c * smoothstep(0.7, 0.97, m) * (0.35 + 0.65 * smoothstep(0.08, 0.3, s)), 1.0);\n" +
            "}\n";

    /** Le framebuffer 0 : la surface de l'écran elle-même. */
    private static final int ECRAN = 0;

    private static final float[] CARRE = {-1f, -1f, 0f, 0f, 1f, -1f, 1f, 0f, -1f, 1f, 0f, 1f, 1f, 1f, 1f, 1f};

    // ------------------------------------------------------------------------------------------------ L'état

    private final int largeur, hauteur;
    private volatile float[] reglages;
    private HandlerThread fil;
    private Handler boucle;
    private EGLDisplay affichage = EGL14.EGL_NO_DISPLAY;
    private EGLContext contexte = EGL14.EGL_NO_CONTEXT;
    private EGLSurface fenetre = EGL14.EGL_NO_SURFACE;
    private EGLConfig reglageEgl;
    private SurfaceTexture texture;
    private Surface entree;
    private int programme, idTexture, aPos, aTex, uTexMat, uPas, uGrain, uGrainSR;
    /** Un pas de couleur de l'écran : 1/1023 en 10 bits, 1/255 en 8 bits (pour le grain final). */
    private float pasCouleur = 1f / 255f;
    private final int[] uReglages = new int[11];
    // Super Résolution : programme (0 = indisponible), image intermédiaire à la taille du stream.
    private int programmeSR, aPosSR, aTexSR, uInfosSR, uTranchantSR, uEntreeSR, tampon, imageTampon;
    private volatile String etatSR;
    private boolean tampon16;
    // Mode IA : les deux réseaux lus (le lourd d'abord ; le léger si le téléphone n'arrive pas à suivre).
    private java.util.List<ReseauIA.Passe> reseauLourd, reseauLeger;
    // 1.3.2 : clarté et exposition automatique (Divin, IA). La lumière moyenne vient d'une petite image 128×64.
    private volatile float magie;
    private int programmeMoy, aPosMoy, aTexMoy, uTexMatMoy, imageMoy, tamponMoy, uMagie, uMoy, uClarte;
    private boolean moyPrete;
    // 1.1.6 : mode frais. Toutes les 2 s on regarde la chaleur selon Android. Tiède : 60 images/s au plus à l'écran et
    // halo / exposition mesurés une image sur deux. Chaud : en plus, sans halo ni clarté (couleurs gardées).
    private Context appli;
    private int chaleur = -1, image;
    // 1.1.7 : mode batterie. Pas branché : 60 images/s au plus, mesures une image sur quatre, pas de réseau IA
    // (la Super Résolution Snapdragon le remplace). Batterie à 20 % ou moins : en plus sans halo ni clarté.
    private boolean surBatterie;
    private long batterieVue;
    private int niveauBatterie = 100;
    private long chaleurVue, dernierDessin;
    public static volatile String etatChaleur;
    // 1.3.3 : le halo des lumières vives.
    private int programmeEclat, aPosEclat, aTexEclat, uTexMatEclat, imageEclat, tamponEclat, uEclat, uBiais;
    private boolean eclatPret;
    private ReseauIA reseau;
    private int vues, sautees;
    private final float[] matrice = new float[16];
    private FloatBuffer sommets;
    private final AtomicInteger enAttente = new AtomicInteger();
    private boolean dessinPrevu, fini;

    private FiltreVideo(float[] reglages, int largeur, int hauteur) {
        this.reglages = reglages;
        this.largeur = largeur;
        this.hauteur = hauteur;
    }

    /** La surface où le décodeur doit écrire. */
    public Surface entree() { return entree; }

    private boolean lancer(final Surface ecran) {
        fil = new HandlerThread("StreamTouch-filtre", android.os.Process.THREAD_PRIORITY_DISPLAY);
        fil.start();
        boucle = new Handler(fil.getLooper());
        final boolean[] ok = {false};
        final CountDownLatch pret = new CountDownLatch(1);
        boucle.post(() -> {
            try {
                preparer(ecran);
                ok[0] = true;
            } catch (Throwable t) {
                noterErreur(t);
            } finally {
                pret.countDown();
            }
        });
        if (!attendre(pret, 2000)) erreur = "délai dépassé";
        return ok[0];
    }

    /** Fait afficher le filtre à l'écran, une fois que le décodeur a quitté l'écran pour l'entrée du filtre. */
    public boolean brancher(final Surface ecran) {
        Handler h = boucle;
        if (h == null || ecran == null || !ecran.isValid()) return false;
        final boolean[] ok = {false};
        final CountDownLatch pret = new CountDownLatch(1);
        h.post(() -> {
            try {
                prendreEcran(ecran);
                ok[0] = true;
            } catch (Throwable t) {
                noterErreur(t);
            } finally {
                pret.countDown();
            }
        });
        if (!attendre(pret, 2000)) erreur = "délai dépassé (écran)";
        return ok[0];
    }

    private static void noterErreur(Throwable t) {
        Log.w(TAG, "Filtre indisponible, affichage direct", t);
        String m = t.getMessage();
        erreur = m != null ? m : t.getClass().getSimpleName();
    }

    private static String codeEgl() { return " (0x" + Integer.toHexString(EGL14.eglGetError()) + ")"; }

    /** Sur le fil du filtre : quitte la petite surface d'attente pour l'écran. */
    private void prendreEcran(Surface ecran) {
        EGLSurface surEcran = EGL14.eglCreateWindowSurface(affichage, reglageEgl, ecran, new int[]{EGL14.EGL_NONE}, 0);
        if (surEcran == EGL14.EGL_NO_SURFACE) throw new IllegalStateException("EGL : écran pris" + codeEgl());
        if (!EGL14.eglMakeCurrent(affichage, surEcran, surEcran, contexte)) {
            String code = codeEgl();
            EGL14.eglDestroySurface(affichage, surEcran);
            throw new IllegalStateException("EGL : écran refusé" + code);
        }
        EGL14.eglSwapInterval(affichage, 0);
        EGL14.eglDestroySurface(affichage, fenetre);
        fenetre = surEcran;
    }

    /** ecran = null : le filtre démarre sur une petite surface d'attente (pour basculer en cours de stream). */
    private void preparer(Surface ecran) {
        affichage = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY);
        int[] versionEgl = new int[2];
        if (affichage == EGL14.EGL_NO_DISPLAY || !EGL14.eglInitialize(affichage, versionEgl, 0, versionEgl, 1)) {
            throw new IllegalStateException("EGL : pas d'affichage");
        }
        int typeSurface = ecran != null ? EGL14.EGL_WINDOW_BIT : EGL14.EGL_WINDOW_BIT | EGL14.EGL_PBUFFER_BIT;
        // OpenGL ES 3 d'abord (la Super Résolution en a besoin), sinon ES 2 : couleurs sans Super Résolution.
        boolean es3 = true;
        reglageEgl = ecran != null ? configEgl10(EGLExt.EGL_OPENGL_ES3_BIT_KHR, typeSurface) : null;
        if (reglageEgl != null) pasCouleur = 1f / 1023f;
        else reglageEgl = configEgl(EGLExt.EGL_OPENGL_ES3_BIT_KHR, typeSurface);
        if (reglageEgl != null) {
            contexte = EGL14.eglCreateContext(affichage, reglageEgl, EGL14.EGL_NO_CONTEXT,
                    new int[]{EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE}, 0);
        }
        if (reglageEgl == null || contexte == EGL14.EGL_NO_CONTEXT) {
            es3 = false;
            pasCouleur = 1f / 255f;
            reglageEgl = configEgl(EGL14.EGL_OPENGL_ES2_BIT, typeSurface);
            if (reglageEgl == null) throw new IllegalStateException("EGL : pas de configuration" + codeEgl());
            contexte = EGL14.eglCreateContext(affichage, reglageEgl, EGL14.EGL_NO_CONTEXT,
                    new int[]{EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE}, 0);
        }
        if (contexte == EGL14.EGL_NO_CONTEXT) throw new IllegalStateException("EGL : pas de contexte" + codeEgl());
        if (ecran != null) {
            fenetre = EGL14.eglCreateWindowSurface(affichage, reglageEgl, ecran, new int[]{EGL14.EGL_NONE}, 0);
            if (fenetre == EGL14.EGL_NO_SURFACE && pasCouleur < 1f / 255f) {
                // L'écran refuse le 10 bits : retour au 8 bits, même contexte impossible, on recommence proprement.
                EGL14.eglDestroyContext(affichage, contexte);
                pasCouleur = 1f / 255f;
                reglageEgl = configEgl(EGLExt.EGL_OPENGL_ES3_BIT_KHR, typeSurface);
                if (reglageEgl == null) throw new IllegalStateException("EGL : pas de configuration 8 bits" + codeEgl());
                contexte = EGL14.eglCreateContext(affichage, reglageEgl, EGL14.EGL_NO_CONTEXT,
                        new int[]{EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE}, 0);
                fenetre = EGL14.eglCreateWindowSurface(affichage, reglageEgl, ecran, new int[]{EGL14.EGL_NONE}, 0);
            }
            if (fenetre == EGL14.EGL_NO_SURFACE) throw new IllegalStateException("EGL : pas de surface d'écran" + codeEgl());
        } else {
            fenetre = EGL14.eglCreatePbufferSurface(affichage, reglageEgl,
                    new int[]{EGL14.EGL_WIDTH, 1, EGL14.EGL_HEIGHT, 1, EGL14.EGL_NONE}, 0);
            if (fenetre == EGL14.EGL_NO_SURFACE) throw new IllegalStateException("EGL : pas de surface d'attente" + codeEgl());
        }
        if (!EGL14.eglMakeCurrent(affichage, fenetre, fenetre, contexte)) throw new IllegalStateException("EGL : makeCurrent" + codeEgl());
        // Pas d'attente de l'écran : l'image part dès qu'elle est prête (le plus faible retard possible).
        if (ecran != null) EGL14.eglSwapInterval(affichage, 0);

        programme = programme(SOMMETS, PIXELS);
        aPos = GLES20.glGetAttribLocation(programme, "aPos");
        aTex = GLES20.glGetAttribLocation(programme, "aTex");
        uTexMat = GLES20.glGetUniformLocation(programme, "uTexMat");
        uPas = GLES20.glGetUniformLocation(programme, "uPas");
        uGrain = GLES20.glGetUniformLocation(programme, "uGrain");
        String[] noms = {"uVibrance", "uSaturation", "uContraste", "uLumiere", "uGamma", "uChaleur", "uNettete",
                "uVignette", "uLissage", "uLignes", "uContours"};
        for (int i = 0; i < noms.length; i++) uReglages[i] = GLES20.glGetUniformLocation(programme, noms[i]);
        uMagie = GLES20.glGetUniformLocation(programme, "uMagie");
        uClarte = GLES20.glGetUniformLocation(programme, "uClarte");
        uBords = GLES20.glGetUniformLocation(programme, "uBords");
        uMoy = GLES20.glGetUniformLocation(programme, "uMoy");
        uEclat = GLES20.glGetUniformLocation(programme, "uEclat");
        uBiais = GLES20.glGetUniformLocation(programme, "uBiais");
        preparerMoy();
        preparerEclat();
        sommets = ByteBuffer.allocateDirect(CARRE.length * 4).order(ByteOrder.nativeOrder()).asFloatBuffer();
        sommets.put(CARRE).position(0);
        if (es3) preparerSR();
        if (es3 && programmeSR != 0 && tampon16) preparerIA(reseauLourd != null ? reseauLourd : reseauLeger);

        int[] ids = new int[1];
        GLES20.glGenTextures(1, ids, 0);
        idTexture = ids[0];
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, idTexture);
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR);
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR);
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
        GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
        verifier("texture");

        texture = new SurfaceTexture(idTexture);
        texture.setDefaultBufferSize(largeur, hauteur);
        texture.setOnFrameAvailableListener(st -> {
            enAttente.incrementAndGet();
            if (!dessinPrevu && !fini) {
                dessinPrevu = true;
                boucle.post(this::dessiner);
            }
        }, boucle);
        entree = new Surface(texture);
    }

    /** Une image (ou plusieurs, si on a pris du retard : on ne garde que la dernière) : filtrer et afficher. */
    private void dessiner() {
        dessinPrevu = false;
        if (fini || texture == null) return;
        try {
            int n = enAttente.getAndSet(0);
            for (int i = 0; i < Math.max(1, n); i++) texture.updateTexImage();
            if (reseau != null) surveillerIA(n);
            long maintenant = System.nanoTime();
            if (appli != null && maintenant - chaleurVue > 2_000_000_000L) {
                chaleurVue = maintenant;
                int t = Appareil.thermique(appli);
                float deg = Appareil.temperature(appli);
                if (!Float.isNaN(deg)) t = Math.max(t, deg >= 43f ? 3 : deg >= 39f ? 2 : t);
                chaleur = t;
                if (maintenant - batterieVue > 10_000_000_000L) {
                    batterieVue = maintenant;
                    surBatterie = !Appareil.enCharge(appli);
                    niveauBatterie = Appareil.batterie(appli);
                }
                etatChaleur = t >= 3 ? "frais fort" : t >= 2 ? "frais" : surBatterie ? "économie batterie" : null;
            }
            // Tiède ou plus : on n'affiche pas plus de 60 images par seconde (le décodeur suit, l'écran souffle).
            if (chaleur >= 2 && maintenant - dernierDessin < 15_000_000L) return;
            dernierDessin = maintenant;
            image++;
            texture.getTransformMatrix(matrice);
            int[] taille = new int[2];
            EGL14.eglQuerySurface(affichage, fenetre, EGL14.EGL_WIDTH, taille, 0);
            EGL14.eglQuerySurface(affichage, fenetre, EGL14.EGL_HEIGHT, taille, 1);
            int ecranL = taille[0], ecranH = taille[1];
            // Super Résolution seulement si l'écran est vraiment plus grand que le stream.
            boolean sr = programmeSR != 0 && (ecranL > largeur * 1.02f || ecranH > hauteur * 1.02f);
            boolean ia = sr && reseau != null && !surBatterie;
            String etat = sr ? (ia ? "IA " + reseau.nom + " · " : "") + largeur + "×" + hauteur + " → " + ecranL + "×" + ecranH : null;
            if (etat == null ? etatSR != null : !etat.equals(etatSR)) etatSR = etat;

            boolean faible = surBatterie && niveauBatterie >= 0 && niveauBatterie <= 20;
            float m = moyPrete && chaleur < 3 && !faible ? magie : 0f;
            boolean mesure = surBatterie ? (image & 3) == 0 : chaleur < 2 || (image & 1) == 0;
            if (m > 0f && mesure) mesurerMoy();
            if (m > 0f && eclatPret && mesure) mesurerEclat();
            // Passe 1 : couleurs, anti-bandes, netteté. Vers l'image intermédiaire si on agrandit ensuite.
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, sr ? tampon : ECRAN);
            GLES20.glViewport(0, 0, sr ? largeur : ecranL, sr ? hauteur : ecranH);
            GLES20.glUseProgram(programme);
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, idTexture);
            GLES20.glUniformMatrix4fv(uTexMat, 1, false, matrice, 0);
            GLES20.glUniform2f(uPas, 1f / largeur, 1f / hauteur);
            // Le grain final se met à la dernière passe (ici sans agrandissement, sinon après la Super Résolution).
            GLES20.glUniform1f(uGrain, sr ? (tampon16 ? 0f : 1f / 255f) : pasCouleur);
            float[] r = reglages;
            // 1.1.16 : avant le réseau de neurones, l'image est en demi-définition : la netteté, le lissage et la
            // clarté y faisaient des contours épais, des aplats et des halos que l'IA grossissait ensuite (aspect
            // « peinture »). Le réseau reçoit maintenant une image propre : pas de netteté ni de clarté, lissage léger.
            for (int i = 0; i < uReglages.length; i++) {
                float v = r[i];
                if (ia && i == 6) v = 0f;
                if (ia && i == 8) v *= .35f;
                GLES20.glUniform1f(uReglages[i], v);
            }
            GLES20.glUniform1f(uMagie, m);
            GLES20.glUniform1f(uBords, bords);
            GLES20.glUniform1f(uClarte, ia ? 0f : 1f);
            GLES20.glActiveTexture(GLES20.GL_TEXTURE1);
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageMoy);
            GLES20.glUniform1i(uMoy, 1);
            GLES20.glActiveTexture(GLES20.GL_TEXTURE2);
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageEclat);
            GLES20.glUniform1i(uEclat, 2);
            // Le niveau de flou du halo ne dépend pas de la taille de la passe : on annule le niveau automatique.
            float largeurPasse = sr ? largeur : ecranL;
            GLES20.glUniform1f(uBiais, (float) (Math.log(largeurPasse / 512f) / Math.log(2)));
            GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
            carre(aPos, aTex);
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);

            if (ia) {
                // Passes 2 à 26 : le réseau de neurones double la définition, puis l'image part à l'écran.
                reseau.dessiner(imageTampon, ecranL, ecranH, pasCouleur, sommets);
            } else if (sr) {
                // Passe 2 : Super Résolution Snapdragon, de la taille du stream à celle de l'écran.
                GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
                GLES20.glViewport(0, 0, ecranL, ecranH);
                GLES20.glUseProgram(programmeSR);
                GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageTampon);
                GLES20.glUniform1i(uEntreeSR, 0);
                GLES20.glUniform4f(uInfosSR, 1f / largeur, 1f / hauteur, largeur, hauteur);
                GLES20.glUniform1f(uTranchantSR, 2f);
                GLES20.glUniform1f(uGrainSR, pasCouleur);
                carre(aPosSR, aTexSR);
                GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
            }
            EGL14.eglSwapBuffers(affichage, fenetre);
        } catch (Throwable t) {
            // Fin du stream en cours (écran parti) : rien à faire, l'arrêt suit.
            Log.w(TAG, "Image non filtrée", t);
        }
    }

    /** Arrête tout (à appeler quand l'écran disparaît). Attend que le fil ait lâché l'écran. */
    public void arreter() {
        if (actif == this) actif = null;
        Handler h = boucle;
        if (h == null) return;
        final CountDownLatch fait = new CountDownLatch(1);
        h.post(() -> {
            fini = true;
            try {
                if (reseau != null) {
                    reseau.liberer();
                    reseau = null;
                }
                if (texture != null) {
                    texture.setOnFrameAvailableListener(null);
                    texture.release();
                }
                if (entree != null) entree.release();
                if (affichage != EGL14.EGL_NO_DISPLAY) {
                    EGL14.eglMakeCurrent(affichage, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT);
                    if (fenetre != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(affichage, fenetre);
                    if (contexte != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(affichage, contexte);
                    EGL14.eglReleaseThread();
                }
            } catch (Throwable t) {
                Log.w(TAG, "Arrêt du filtre", t);
            } finally {
                texture = null;
                entree = null;
                fenetre = EGL14.EGL_NO_SURFACE;
                contexte = EGL14.EGL_NO_CONTEXT;
                fait.countDown();
            }
        });
        attendre(fait, 1000);
        fil.quitSafely();
        boucle = null;
    }

    /** Attend le fil du filtre, au plus ms millisecondes. Rend false si le temps est dépassé ou si on est interrompu. */
    private static boolean attendre(CountDownLatch signal, long ms) {
        try {
            return signal.await(ms, TimeUnit.MILLISECONDS);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt(); // l'interruption reste visible pour l'appelant
            return false;
        }
    }

    // ------------------------------------------------------------------------------------------------ Outils GL

    /** Une configuration d'affichage 8 bits par couleur pour ce type de rendu, ou null s'il n'y en a pas. */
    private EGLConfig configEgl(int typeRendu, int typeSurface) {
        int[] demande = {EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8,
                EGL14.EGL_RENDERABLE_TYPE, typeRendu, EGL14.EGL_SURFACE_TYPE, typeSurface, EGL14.EGL_NONE};
        EGLConfig[] trouvees = new EGLConfig[1];
        int[] combien = new int[1];
        boolean ok = EGL14.eglChooseConfig(affichage, demande, 0, trouvees, 0, 1, combien, 0);
        return ok && combien[0] > 0 ? trouvees[0] : null;
    }

    /** Une configuration 10 bits par couleur (écran 10 bits), ou null. */
    private EGLConfig configEgl10(int typeRendu, int typeSurface) {
        int[] demande = {EGL14.EGL_RED_SIZE, 10, EGL14.EGL_GREEN_SIZE, 10, EGL14.EGL_BLUE_SIZE, 10, EGL14.EGL_ALPHA_SIZE, 2,
                EGL14.EGL_RENDERABLE_TYPE, typeRendu, EGL14.EGL_SURFACE_TYPE, typeSurface, EGL14.EGL_NONE};
        EGLConfig[] trouvees = new EGLConfig[8];
        int[] combien = new int[1];
        if (!EGL14.eglChooseConfig(affichage, demande, 0, trouvees, 0, trouvees.length, combien, 0)) return null;
        int[] v = new int[1];
        for (int i = 0; i < combien[0]; i++) {
            EGL14.eglGetConfigAttrib(affichage, trouvees[i], EGL14.EGL_RED_SIZE, v, 0);
            if (v[0] == 10) return trouvees[i];
        }
        return null;
    }

    /** Le carré plein écran pour le programme en cours (positions puis coordonnées d'image). */
    private void carre(int attributPos, int attributTex) {
        sommets.position(0);
        GLES20.glVertexAttribPointer(attributPos, 2, GLES20.GL_FLOAT, false, 16, sommets);
        GLES20.glEnableVertexAttribArray(attributPos);
        sommets.position(2);
        GLES20.glVertexAttribPointer(attributTex, 2, GLES20.GL_FLOAT, false, 16, sommets);
        GLES20.glEnableVertexAttribArray(attributTex);
    }

    /** Super Résolution (OpenGL ES 3.1) et son image intermédiaire. Si le téléphone refuse : agrandissement simple. */
    private void preparerSR() {
        try {
            programmeSR = programme(SOMMETS_SR, PIXELS_SR);
            aPosSR = GLES20.glGetAttribLocation(programmeSR, "aPos");
            aTexSR = GLES20.glGetAttribLocation(programmeSR, "aTex");
            uInfosSR = GLES20.glGetUniformLocation(programmeSR, "uInfos");
            uTranchantSR = GLES20.glGetUniformLocation(programmeSR, "uTranchant");
            uEntreeSR = GLES20.glGetUniformLocation(programmeSR, "uEntree");
            uGrainSR = GLES20.glGetUniformLocation(programmeSR, "uGrainSR");
            int[] id = new int[1];
            GLES20.glGenTextures(1, id, 0);
            imageTampon = id[0];
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageTampon);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glGenFramebuffers(1, id, 0);
            tampon = id[0];
            int complet = GLES20.GL_FRAMEBUFFER_UNSUPPORTED;
            String ext = GLES20.glGetString(GLES20.GL_EXTENSIONS);
            if (ext != null && (ext.contains("GL_EXT_color_buffer_half_float") || ext.contains("GL_EXT_color_buffer_float"))) {
                GLES20.glTexImage2D(GLES20.GL_TEXTURE_2D, 0, android.opengl.GLES30.GL_RGBA16F, largeur, hauteur, 0,
                        GLES20.GL_RGBA, android.opengl.GLES30.GL_HALF_FLOAT, null);
                GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tampon);
                GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D,
                        imageTampon, 0);
                complet = GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER);
                tampon16 = complet == GLES20.GL_FRAMEBUFFER_COMPLETE;
                GLES20.glGetError();
            }
            if (!tampon16) {
                GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageTampon);
                GLES20.glTexImage2D(GLES20.GL_TEXTURE_2D, 0, GLES20.GL_RGBA, largeur, hauteur, 0, GLES20.GL_RGBA,
                        GLES20.GL_UNSIGNED_BYTE, null);
                GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tampon);
                GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D,
                        imageTampon, 0);
                complet = GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER);
            }
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
            if (complet != GLES20.GL_FRAMEBUFFER_COMPLETE) throw new IllegalStateException("image intermédiaire " + complet);
            verifier("super résolution");
        } catch (Throwable t) {
            Log.w(TAG, "Super Résolution indisponible, agrandissement simple", t);
            programmeSR = 0;
        }
    }

    /** La petite image de lumière moyenne (128×64, avec mipmaps : le dernier niveau est la moyenne). */
    private void preparerMoy() {
        try {
            programmeMoy = programme(SOMMETS, PIXELS_MOY);
            aPosMoy = GLES20.glGetAttribLocation(programmeMoy, "aPos");
            aTexMoy = GLES20.glGetAttribLocation(programmeMoy, "aTex");
            uTexMatMoy = GLES20.glGetUniformLocation(programmeMoy, "uTexMat");
            int[] id = new int[1];
            GLES20.glGenTextures(1, id, 0);
            imageMoy = id[0];
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageMoy);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR_MIPMAP_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexImage2D(GLES20.GL_TEXTURE_2D, 0, GLES20.GL_RGBA, 128, 64, 0, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, null);
            GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
            GLES20.glGenFramebuffers(1, id, 0);
            tamponMoy = id[0];
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tamponMoy);
            GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D, imageMoy, 0);
            if (GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER) != GLES20.GL_FRAMEBUFFER_COMPLETE) throw new IllegalStateException("moyenne");
            GLES20.glClearColor(.32f, .32f, .32f, 1f);
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT);
            GLES20.glClearColor(0f, 0f, 0f, 1f);
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
            GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
            moyPrete = true;
        } catch (Throwable e) {
            Log.w(TAG, "Exposition automatique indisponible", e);
            moyPrete = false;
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
        }
    }

    /** L'image des lumières vives, 512×256 avec mipmaps (ses niveaux font un flou doux à plusieurs tailles). */
    private void preparerEclat() {
        try {
            programmeEclat = programme(SOMMETS, PIXELS_ECLAT);
            aPosEclat = GLES20.glGetAttribLocation(programmeEclat, "aPos");
            aTexEclat = GLES20.glGetAttribLocation(programmeEclat, "aTex");
            uTexMatEclat = GLES20.glGetUniformLocation(programmeEclat, "uTexMat");
            int[] id = new int[1];
            GLES20.glGenTextures(1, id, 0);
            imageEclat = id[0];
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageEclat);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR_MIPMAP_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexImage2D(GLES20.GL_TEXTURE_2D, 0, GLES20.GL_RGBA, 512, 256, 0, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, null);
            GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
            GLES20.glGenFramebuffers(1, id, 0);
            tamponEclat = id[0];
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tamponEclat);
            GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D, imageEclat, 0);
            if (GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER) != GLES20.GL_FRAMEBUFFER_COMPLETE) throw new IllegalStateException("éclat");
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT);
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
            GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
            eclatPret = true;
        } catch (Throwable e) {
            Log.w(TAG, "Halo indisponible", e);
            eclatPret = false;
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, ECRAN);
        }
    }

    private void mesurerEclat() {
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tamponEclat);
        GLES20.glViewport(0, 0, 512, 256);
        GLES20.glUseProgram(programmeEclat);
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, idTexture);
        GLES20.glUniformMatrix4fv(uTexMatEclat, 1, false, matrice, 0);
        carre(aPosEclat, aTexEclat);
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageEclat);
        GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
    }

    /** Met à jour la lumière moyenne (mélangée à 8 % avec les images d'avant : pas de pompage). */
    private void mesurerMoy() {
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, tamponMoy);
        GLES20.glViewport(0, 0, 128, 64);
        GLES20.glUseProgram(programmeMoy);
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, idTexture);
        GLES20.glUniformMatrix4fv(uTexMatMoy, 1, false, matrice, 0);
        GLES20.glEnable(GLES20.GL_BLEND);
        GLES20.glBlendColor(0f, 0f, 0f, .08f);
        GLES20.glBlendFunc(GLES20.GL_CONSTANT_ALPHA, GLES20.GL_ONE_MINUS_CONSTANT_ALPHA);
        carre(aPosMoy, aTexMoy);
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
        GLES20.glDisable(GLES20.GL_BLEND);
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageMoy);
        GLES20.glGenerateMipmap(GLES20.GL_TEXTURE_2D);
    }

    /** Mode IA : prépare le réseau (après la Super Résolution, qui fournit l'image intermédiaire en demi-flottant). */
    private void preparerIA(java.util.List<ReseauIA.Passe> passes) {
        if (passes == null) return;
        try {
            reseau = new ReseauIA(passes, largeur, hauteur, passes == reseauLeger ? "8" : "16");
        } catch (Throwable t) {
            Log.w(TAG, "Réseau IA refusé", t);
            reseau = null;
            if (passes != reseauLeger && reseauLeger != null) preparerIA(reseauLeger);
        }
        vues = 0;
        sautees = 0;
    }

    /**
     * Mode IA : si le téléphone saute plus d'une image sur huit (il n'arrive pas à suivre), on passe au réseau léger,
     * puis, s'il ne suit toujours pas, à la Super Résolution Snapdragon (bien plus rapide).
     */
    private void surveillerIA(int recues) {
        vues++;
        if (recues > 1) sautees += recues - 1;
        if (vues < 240) return;
        boolean lent = sautees * 8 > vues;
        vues = 0;
        sautees = 0;
        if (!lent) return;
        boolean etaitLourd = "16".equals(reseau.nom);
        reseau.liberer();
        reseau = null;
        if (etaitLourd && reseauLeger != null) {
            Log.i(TAG, "IA : passage au réseau léger");
            preparerIA(reseauLeger);
        } else {
            Log.i(TAG, "IA : trop lourd pour ce téléphone, Super Résolution Snapdragon");
        }
    }

    private static int programme(String sommets, String pixels) {
        int vs = shader(GLES20.GL_VERTEX_SHADER, sommets), fs = shader(GLES20.GL_FRAGMENT_SHADER, pixels);
        int p = GLES20.glCreateProgram();
        GLES20.glAttachShader(p, vs);
        GLES20.glAttachShader(p, fs);
        GLES20.glLinkProgram(p);
        int[] ok = new int[1];
        GLES20.glGetProgramiv(p, GLES20.GL_LINK_STATUS, ok, 0);
        if (ok[0] == 0) {
            String log = GLES20.glGetProgramInfoLog(p);
            GLES20.glDeleteProgram(p);
            throw new IllegalStateException("Programme : " + log);
        }
        return p;
    }

    private static int shader(int type, String code) {
        int s = GLES20.glCreateShader(type);
        GLES20.glShaderSource(s, code);
        GLES20.glCompileShader(s);
        int[] ok = new int[1];
        GLES20.glGetShaderiv(s, GLES20.GL_COMPILE_STATUS, ok, 0);
        if (ok[0] == 0) {
            String log = GLES20.glGetShaderInfoLog(s);
            GLES20.glDeleteShader(s);
            throw new IllegalStateException("Shader : " + log);
        }
        return s;
    }

    private static void verifier(String etape) {
        int e = GLES20.glGetError();
        if (e != GLES20.GL_NO_ERROR) throw new IllegalStateException(etape + " : erreur GL " + e);
    }
}
