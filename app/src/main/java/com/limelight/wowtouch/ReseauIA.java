package com.limelight.wowtouch;

import android.content.Context;
import android.opengl.GLES20;
import android.opengl.GLES30;
import android.util.Log;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.FloatBuffer;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Streaming Touch, Made in Rappace : le mode IA. Un vrai réseau de neurones (FSRCNNX de igv, LGPL-3.0, voir
 * licenses/FSRCNNX-LGPL-3.0.txt) double la définition du stream sur la puce graphique du téléphone. Il a été entraîné
 * pour retrouver les détails fins et effacer les défauts de compression. Il travaille sur la lumière (là où l'œil voit
 * les détails) ; les couleurs suivent l'agrandissement simple, puis on les recolle.
 *
 * Les fichiers du réseau sont au format des shaders de mpv (//!HOOK, //!BIND, //!SAVE...). On les lit tels quels et on
 * en fait une suite de passes OpenGL ES 3, chacune à la taille du stream, vers des images en demi-flottant.
 */
final class ReseauIA {
    private static final String TAG = "StreamTouchIA";
    static final String LOURD = "wowtouch/ia/FSRCNNX_x2_16-0-4-1.glsl";
    static final String LEGER = "wowtouch/ia/FSRCNNX_x2_8-0-4-1.glsl";

    /** Une passe lue dans le fichier. */
    static final class Passe {
        final List<String> entrees = new ArrayList<>();
        String sortie, corps;
        boolean finale; // la passe « aggregation » (taille ×2) : on la fait nous-mêmes, avec les couleurs.
    }

    private static final Map<String, List<Passe>> cache = new HashMap<>();

    /** Lit un réseau dans les fichiers de l'appli (une fois). Rend null s'il est illisible. */
    static synchronized List<Passe> lire(Context c, String fichier) {
        if (cache.containsKey(fichier)) return cache.get(fichier);
        List<Passe> passes = null;
        try (InputStream in = c.getAssets().open(fichier)) {
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            byte[] tampon = new byte[65536];
            int n;
            while ((n = in.read(tampon)) > 0) b.write(tampon, 0, n);
            passes = decouper(b.toString("UTF-8"));
        } catch (Exception e) {
            Log.w(TAG, "Réseau illisible : " + fichier, e);
        }
        cache.put(fichier, passes);
        return passes;
    }

    static List<Passe> decouper(String texte) {
        List<Passe> passes = new ArrayList<>();
        String[] blocs = texte.split("//!HOOK");
        for (int i = 1; i < blocs.length; i++) {
            Passe p = new Passe();
            StringBuilder corps = new StringBuilder();
            for (String ligne : blocs[i].split("\n")) {
                String l = ligne.trim();
                if (l.startsWith("//!BIND ")) p.entrees.add(l.substring(8).trim());
                else if (l.startsWith("//!SAVE ")) p.sortie = l.substring(8).trim();
                else if (l.startsWith("//!WIDTH")) p.finale = true;
                else if (!l.startsWith("//!") && !l.equals("LUMA")) corps.append(ligne).append('\n');
            }
            p.corps = corps.toString();
            if (!p.finale && p.sortie == null) return null;
            passes.add(p);
        }
        return passes.isEmpty() ? null : passes;
    }

    // ------------------------------------------------------------------------------------------ Sur la puce graphique

    private static final String SOMMETS =
            "#version 310 es\n" +
            "layout(location = 0) in vec4 aPos;\n" +
            "layout(location = 1) in vec4 aTex;\n" +
            "out highp vec2 vTex;\n" +
            "void main() {\n" +
            "  gl_Position = aPos;\n" +
            "  vTex = aTex.xy;\n" +
            "}\n";

    // Lumière vidéo (BT.709), comme le Y' sur lequel le réseau a appris.
    private static final String LUMIERE = "vec3(0.2126, 0.7152, 0.0722)";

    /**
     * La dernière passe, vers l'écran : la lumière en double définition sortie du réseau (les 4 sous-pixels rangés dans
     * une image), les couleurs de l'agrandissement simple, recollées autour de la nouvelle lumière. Puis le grain fin.
     */
    private static final String FINALE =
            "#version 310 es\n" +
            "precision highp float;\n" +
            "in highp vec2 vTex;\n" +
            "layout(location = 0) out vec4 sortie;\n" +
            "uniform highp sampler2D uImage;\n" +
            "uniform highp sampler2D uSous;\n" +
            "uniform highp vec2 uTaille;\n" +
            "uniform float uGrain;\n" +
            "void main() {\n" +
            "  highp vec2 f = fract(vTex * uTaille);\n" +
            "  highp vec2 base = vTex + (vec2(0.5) - f) / uTaille;\n" +
            // Le réseau compte les lignes vers le bas, OpenGL vers le haut.
            "  ivec2 i = ivec2(f.x * 2.0, (1.0 - f.y) * 2.0);\n" +
            "  vec4 s = texture(uSous, base);\n" +
            "  float y = s[min(i.x, 1) * 2 + min(i.y, 1)];\n" +
            "  vec3 rgb = texture(uImage, vTex).rgb;\n" +
            "  rgb += y - dot(rgb, " + LUMIERE + ");\n" +
            "  float h1 = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453);\n" +
            "  float h2 = fract(sin(dot(gl_FragCoord.yx, vec2(39.3468, 11.135))) * 24634.6345);\n" +
            "  rgb += (h1 + h2 - 1.0) * uGrain;\n" +
            "  sortie = vec4(clamp(rgb, 0.0, 1.0), 1.0);\n" +
            "}\n";

    private static final class Etape {
        int programme, fbo, sortie;
        int[] uImages, uPas;
        String[] noms;
    }

    private final int largeur, hauteur;
    private final List<Etape> etapes = new ArrayList<>();
    private final Map<String, Integer> images = new HashMap<>();
    private int finale, uImageF, uSousF, uTailleF, uGrainF, sousPixels;
    final String nom;

    /** Prépare toutes les passes (fil du filtre, contexte ES 3 actif). Lève une exception si le téléphone refuse. */
    ReseauIA(List<Passe> passes, int largeur, int hauteur, String nom) {
        this.largeur = largeur;
        this.hauteur = hauteur;
        this.nom = nom;
        for (Passe p : passes) {
            if (p.finale) continue;
            Etape e = new Etape();
            e.noms = p.entrees.toArray(new String[0]);
            e.programme = programme(SOMMETS, pixels(p));
            e.uImages = new int[e.noms.length];
            e.uPas = new int[e.noms.length];
            for (int k = 0; k < e.noms.length; k++) {
                e.uImages[k] = GLES20.glGetUniformLocation(e.programme, "T" + k);
                e.uPas[k] = GLES20.glGetUniformLocation(e.programme, "P" + k);
            }
            e.sortie = image(p.sortie);
            int[] id = new int[1];
            GLES20.glGenFramebuffers(1, id, 0);
            e.fbo = id[0];
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, e.fbo);
            GLES20.glFramebufferTexture2D(GLES20.GL_FRAMEBUFFER, GLES20.GL_COLOR_ATTACHMENT0, GLES20.GL_TEXTURE_2D, e.sortie, 0);
            int etat = GLES20.glCheckFramebufferStatus(GLES20.GL_FRAMEBUFFER);
            if (etat != GLES20.GL_FRAMEBUFFER_COMPLETE) throw new IllegalStateException("IA : image " + p.sortie + " " + etat);
            etapes.add(e);
        }
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, 0);
        Integer sous = images.get("SUBCONV1");
        if (sous == null) throw new IllegalStateException("IA : pas de sortie SUBCONV1");
        sousPixels = sous;
        finale = programme(SOMMETS, FINALE);
        uImageF = GLES20.glGetUniformLocation(finale, "uImage");
        uSousF = GLES20.glGetUniformLocation(finale, "uSous");
        uTailleF = GLES20.glGetUniformLocation(finale, "uTaille");
        uGrainF = GLES20.glGetUniformLocation(finale, "uGrain");
        int err = GLES20.glGetError();
        if (err != GLES20.GL_NO_ERROR) throw new IllegalStateException("IA : erreur GL " + err);
    }

    /** Le programme d'une passe : le corps du fichier, avec les mots de mpv traduits pour OpenGL ES. */
    private static String pixels(Passe p) {
        StringBuilder s = new StringBuilder();
        s.append("#version 310 es\nprecision highp float;\nin highp vec2 vTex;\nlayout(location = 0) out vec4 sortie;\n");
        for (int k = 0; k < p.entrees.size(); k++) {
            String n = p.entrees.get(k), t = "T" + k, pt = "P" + k;
            s.append("uniform highp sampler2D ").append(t).append(";\nuniform highp vec2 ").append(pt).append(";\n");
            s.append("#define ").append(n).append("_pos vTex\n");
            s.append("#define ").append(n).append("_pt ").append(pt).append('\n');
            s.append("#define ").append(n).append("_size (1.0 / ").append(pt).append(")\n");
            // Les décalages de mpv comptent les lignes vers le bas : on retourne l'axe vertical.
            String ou = "(vTex + " + pt + " * (vec2(o) * vec2(1.0, -1.0)))";
            if (n.equals("LUMA")) {
                s.append("#define LUMA_tex(q) vec4(dot(texture(").append(t).append(", q).rgb, ").append(LUMIERE).append("), 0.0, 0.0, 1.0)\n");
                s.append("#define LUMA_texOff(o) LUMA_tex(").append(ou).append(")\n");
            } else {
                s.append("#define ").append(n).append("_tex(q) texture(").append(t).append(", q)\n");
                s.append("#define ").append(n).append("_texOff(o) texture(").append(t).append(", ").append(ou).append(")\n");
            }
        }
        s.append(p.corps);
        s.append("\nvoid main() { sortie = hook(); }\n");
        return s.toString();
    }

    /** Une image du réseau (demi-flottant, à la taille du stream), partagée par son nom. */
    private int image(String nom) {
        Integer deja = images.get(nom);
        if (deja != null) return deja;
        int[] id = new int[1];
        GLES20.glGenTextures(1, id, 0);
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, id[0]);
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_NEAREST);
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_NEAREST);
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
        GLES20.glTexParameteri(GLES20.GL_TEXTURE_2D, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
        GLES30.glTexStorage2D(GLES20.GL_TEXTURE_2D, 1, GLES30.GL_RGBA16F, largeur, hauteur);
        images.put(nom, id[0]);
        return id[0];
    }

    /**
     * Fait tourner le réseau sur l'image filtrée (à la taille du stream), puis dessine le résultat à l'écran.
     * Le framebuffer et la taille de l'écran sont donnés par l'appelant.
     */
    void dessiner(int imageFiltree, int ecranL, int ecranH, float grain, FloatBuffer carre) {
        GLES20.glViewport(0, 0, largeur, hauteur);
        attributs(carre);
        float px = 1f / largeur, py = 1f / hauteur;
        for (Etape e : etapes) {
            GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, e.fbo);
            GLES20.glUseProgram(e.programme);
            for (int k = 0; k < e.noms.length; k++) {
                GLES20.glActiveTexture(GLES20.GL_TEXTURE0 + k);
                GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, e.noms[k].equals("LUMA") ? imageFiltree : images.get(e.noms[k]));
                GLES20.glUniform1i(e.uImages[k], k);
                GLES20.glUniform2f(e.uPas[k], px, py);
            }
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
        }
        GLES20.glBindFramebuffer(GLES20.GL_FRAMEBUFFER, 0);
        GLES20.glViewport(0, 0, ecranL, ecranH);
        GLES20.glUseProgram(finale);
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, imageFiltree);
        GLES20.glUniform1i(uImageF, 0);
        GLES20.glActiveTexture(GLES20.GL_TEXTURE1);
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, sousPixels);
        GLES20.glUniform1i(uSousF, 1);
        GLES20.glUniform2f(uTailleF, largeur, hauteur);
        GLES20.glUniform1f(uGrainF, grain);
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
    }

    private static void attributs(FloatBuffer carre) {
        carre.position(0);
        GLES20.glVertexAttribPointer(0, 2, GLES20.GL_FLOAT, false, 16, carre);
        GLES20.glEnableVertexAttribArray(0);
        carre.position(2);
        GLES20.glVertexAttribPointer(1, 2, GLES20.GL_FLOAT, false, 16, carre);
        GLES20.glEnableVertexAttribArray(1);
    }

    /** Libère tout (fil du filtre). */
    void liberer() {
        for (Etape e : etapes) {
            GLES20.glDeleteProgram(e.programme);
            GLES20.glDeleteFramebuffers(1, new int[]{e.fbo}, 0);
        }
        etapes.clear();
        int[] ids = new int[images.size()];
        int i = 0;
        for (int id : images.values()) ids[i++] = id;
        if (ids.length > 0) GLES20.glDeleteTextures(ids.length, ids, 0);
        images.clear();
        if (finale != 0) GLES20.glDeleteProgram(finale);
        finale = 0;
    }

    private static int programme(String sommets, String pixels) {
        int vs = shader(GLES20.GL_VERTEX_SHADER, sommets), fs = shader(GLES20.GL_FRAGMENT_SHADER, pixels);
        int p = GLES20.glCreateProgram();
        GLES20.glAttachShader(p, vs);
        GLES20.glAttachShader(p, fs);
        GLES20.glLinkProgram(p);
        GLES20.glDeleteShader(vs);
        GLES20.glDeleteShader(fs);
        int[] ok = new int[1];
        GLES20.glGetProgramiv(p, GLES20.GL_LINK_STATUS, ok, 0);
        if (ok[0] == 0) {
            String log = GLES20.glGetProgramInfoLog(p);
            GLES20.glDeleteProgram(p);
            throw new IllegalStateException("IA, programme : " + log);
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
            throw new IllegalStateException("IA, shader : " + log);
        }
        return s;
    }
}
