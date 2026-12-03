package com.limelight.wowtouch;

import java.util.HashMap;
import java.util.Map;

/**
 * Streaming Touch, Made in Rappace : ce que fait chaque doigt posé sur l'écran.
 * - Le joystick de déplacement appuie sur avancer, reculer, gauche, droite.
 * - Un bouton « maintenu » (Sauter, Utiliser, Esc, Carte, Couche 2) garde sa touche tant que le doigt reste.
 * - Un bouton « touché » (Cible, Menu, Clavier, Sacs, Métiers, Talents) agit quand le doigt se lève sans glisser.
 *   Cible maintenue une demi-seconde vise plutôt le cadavre le plus proche.
 * - Le reste de l'écran est la souris : appui = clic, maintien = clic droit, glisser = glisser-déposer,
 * - Deux doigts (1.2.2) : molette, zoom de la caméra (en écartant ou en montant / descendant ensemble).
 * - Un doigt, 3 touchers rapides sur l'écran = sacs (ouvrir / fermer) ; 4 touchers rapides = carte.
 * - Joystick (1.2) : poussé doucement = marcher, poussé à fond = courir (touche « / » du pavé numérique).
 * Aucune dépendance Android : le PC peut le tester.
 */
public final class Doigts {
    public enum Touche { AVANCER, RECULER, GAUCHE, DROITE, SAUT, CIBLE, UTILISER, SACS, CARTE, ECHAP, MENU,
        CADAVRE, CLAVIER, COURSE, METIERS, TALENTS, COUCHE, MARCHE, PAGE_PREC, PAGE_SUIV }
    public enum Endroit { JOYSTICK, ECRAN, SAUT, CIBLE, UTILISER, SACS, CARTE, ECHAP, MENU, CLAVIER, METIERS,
        TALENTS, COUCHE }

    /** Ce que les doigts demandent au jeu. */
    public interface Sortie {
        void touche(Touche touche, boolean appuyee);
        void clic(float x, float y);
        void clicDroit(float x, float y);
        void glisser(float x, float y, boolean bouton);
        void survol(float x, float y);
        void molette(float x, float y, int crans);
    }

    /** Un maintien en cours : où, et jusqu'où l'anneau est rempli (0 à 1). */
    public static final class Maintien {
        public final Endroit endroit;
        public final float x, y, avance;
        Maintien(Endroit endroit, float x, float y, float avance) {
            this.endroit = endroit; this.x = x; this.y = y; this.avance = avance;
        }
    }

    /** Durée d'un maintien : clic droit sur l'écran, cadavre sur Cible. */
    public static final long MAINTIEN_MS = 550;
    /** Part du rayon du joystick avant qu'une direction compte. */
    static final float SEUIL = .24f;

    private static final class Doigt {
        /** 1.2.9 : glissé commencé sur l'arc de sorts (change de page, ne bouge pas la caméra). */
        boolean balayage;
        final Endroit endroit;
        final float departX, departY;
        final long pose;
        float x, y;
        boolean glisse, utilise;
        Doigt(Endroit endroit, float x, float y, long pose) {
            this.endroit = endroit; this.pose = pose;
            this.x = departX = x;
            this.y = departY = y;
        }
    }

    private final Map<Integer, Doigt> doigts = new HashMap<>();
    private final Sortie sortie;
    private final float tolerance;
    private int joystick = -1, glisseur = -1, paireA = -1, paireB = -1;
    private float ecartDepart, milieuDepart;
    /** Deux doigts : 0 = pas encore décidé, 1 = pincer, 2 = monter ou descendre ensemble. */
    private int geste;
    private boolean course;
    /** Marche (joystick peu poussé) en cours : la touche « marcher / courir » a été envoyée. */
    private boolean marche;
    /** Le joystick dose la vitesse (réglage, oui par défaut). */
    private boolean marcheProgressive = true;
    /** Trois ou quatre doigts posés ensemble : leurs numéros, quand le dernier s'est posé, et si c'est réglé. */
    private final java.util.Set<Integer> trio = new java.util.HashSet<>();
    private long trioPose;
    private boolean trioFait;
    /** Touchers rapides d'un doigt sur l'écran : combien, le dernier (heure, place), sacs en attente d'un 4e. */
    private int touchers;
    private long toucherPose, toucherLeve;
    private float toucherX, toucherY;
    private boolean sacsEnAttente;
    private int quatrieme = -1;
    /** 1.2.7 : la zone des sorts (l'arc autour du joystick caméra) : là, taper vite ne compte pas pour sacs / carte. */
    public java.util.function.BiPredicate<Float, Float> zoneSorts;
    /** 1.2.7 : heure (nanosecondes) de la dernière touche « marcher / courir » envoyée. */
    private long marcheDepuis;
    /** Heure du dernier geste « 3 touchers » : les clics de ces touchers ne partent pas dans le jeu. */
    private long dernierGeste = -100000;
    private static final long TOUCHERS_MS = 380, ATTENTE_4E_MS = 330;
    /** Dernière heure connue (pose, avance) : pour juger un geste au moment où un doigt se lève. */
    private long dernierTemps;
    private final boolean[] enfoncees = new boolean[Touche.values().length];

    public Doigts(Sortie sortie, float tolerance) { this.sortie = sortie; this.tolerance = tolerance; }
    public void setMarcheProgressive(boolean oui) { marcheProgressive = oui; }

    private static boolean maintenu(Endroit e) {
        return e == Endroit.SAUT || e == Endroit.UTILISER || e == Endroit.ECHAP || e == Endroit.CARTE || e == Endroit.COUCHE;
    }

    private static Touche toucheDe(Endroit e) {
        switch (e) {
            case SAUT: return Touche.SAUT;
            case CIBLE: return Touche.CIBLE;
            case UTILISER: return Touche.UTILISER;
            case SACS: return Touche.SACS;
            case CARTE: return Touche.CARTE;
            case ECHAP: return Touche.ECHAP;
            case MENU: return Touche.MENU;
            case CLAVIER: return Touche.CLAVIER;
            case METIERS: return Touche.METIERS;
            case TALENTS: return Touche.TALENTS;
            case COUCHE: return Touche.COUCHE;
            default: return null;
        }
    }

    /** Un doigt se pose. */
    public void pose(int id, Endroit endroit, float x, float y, long maintenant) {
        if (doigts.containsKey(id)) return;
        Doigt doigt = new Doigt(endroit, x, y, maintenant);
        doigts.put(id, doigt);
        if (endroit == Endroit.JOYSTICK) {
            // Un deuxième pouce sur le joystick ne clique jamais dans le jeu en dessous.
            if (joystick != -1) doigt.utilise = true;
            else joystick = id;
        } else if (endroit == Endroit.ECRAN) {
            dernierTemps = maintenant;
            if (!trio.isEmpty()) {
                // Un quatrième doigt rejoint le groupe (carte).
                if (!trioFait && trio.size() < 4) {
                    trio.add(id);
                    trioPose = maintenant;
                }
                doigt.utilise = true;
            } else if (paireA != -1) {
                doigt.utilise = true;
            } else if (glisseur != -1) doigt.utilise = true;
            else if (sacsEnAttente && maintenant - toucherLeve < ATTENTE_4E_MS && seul(id)
                    && (zoneSorts == null || !zoneSorts.test(x, y))) {
                sacsEnAttente = false;
                quatrieme = id;
                doigt.utilise = true;
            } else {
                // Un deuxième doigt : les deux font la molette (zoom de la caméra).
                for (Map.Entry<Integer, Doigt> autre : doigts.entrySet()) {
                    Doigt d = autre.getValue();
                    if (autre.getKey() == id || d.endroit != Endroit.ECRAN || d.utilise) continue;
                    paireA = autre.getKey();
                    paireB = id;
                    ecartDepart = (float) Math.hypot(d.x - doigt.x, d.y - doigt.y);
                    milieuDepart = (d.y + doigt.y) / 2;
                    geste = 0;
                    d.utilise = doigt.utilise = true;
                    break;
                }
            }
        }
        majMaintenues();
    }

    private boolean seul(int id) {
        for (Map.Entry<Integer, Doigt> e : doigts.entrySet()) if (e.getKey() != id && e.getValue().endroit == Endroit.ECRAN) return false;
        return true;
    }

    /** Le temps passe : les maintiens arrivés au bout agissent. */
    public void avance(long maintenant) {
        dernierTemps = maintenant;
        // Trois touchers et pas de quatrième : les sacs.
        if (sacsEnAttente && maintenant - toucherLeve >= ATTENTE_4E_MS) {
            sacsEnAttente = false;
            touchers = 0;
            pression(Touche.SACS);
        }
        if (glisseur != -1 || paireA != -1 || !trio.isEmpty()) return;
        for (Doigt d : doigts.values()) {
            if (d.glisse || d.utilise || maintenant - d.pose < MAINTIEN_MS) continue;
            if (d.endroit == Endroit.CIBLE) {
                d.utilise = true;
                pression(Touche.CADAVRE);
            } else if (d.endroit == Endroit.ECRAN) {
                d.utilise = true;
                sortie.clicDroit(d.x, d.y);
            } else if (d.endroit == Endroit.CLAVIER) {
                // Maintenir Clavier ouvre le menu rond (utile quand le bouton Menu est caché).
                d.utilise = true;
                pression(Touche.MENU);
            }
        }
    }

    /** Le maintien le plus avancé, ou null. */
    public Maintien maintienEnCours(long maintenant) {
        if (glisseur != -1 || paireA != -1 || !trio.isEmpty()) return null;
        Maintien plus = null;
        for (Doigt d : doigts.values()) {
            if ((d.endroit != Endroit.CIBLE && d.endroit != Endroit.ECRAN && d.endroit != Endroit.CLAVIER) || d.glisse || d.utilise) continue;
            float part = Math.min(1, (maintenant - d.pose) / (float) MAINTIEN_MS);
            if (plus == null || part > plus.avance) plus = new Maintien(d.endroit, d.x, d.y, part);
        }
        return plus;
    }

    /** Un doigt appuie encore sur ce bouton (pour le dessiner enfoncé). */
    public boolean appuye(Endroit endroit) {
        for (Doigt d : doigts.values()) if (d.endroit == endroit && !d.utilise && !d.glisse) return true;
        return false;
    }

    /** Course automatique lancée ici, pas encore arrêtée par avancer ou reculer. */
    public boolean enCourse() { return course; }
    /** Course automatique lancée ou arrêtée ailleurs (double appui, menu). */
    public void basculeCourse() { course = !course; }

    /** Avant de lire un mouvement à deux doigts : la position de chacun. */
    public void placePaire(int id, float x, float y) {
        if (id != paireA && id != paireB) return;
        Doigt d = doigts.get(id);
        if (d != null) { d.x = x; d.y = y; }
    }

    /** Un doigt glisse. */
    public void bouge(int id, float x, float y, float joyX, float joyY, float rayon) {
        Doigt d = doigts.get(id);
        if (d == null) return;
        d.x = x;
        d.y = y;
        if (Math.hypot(x - d.departX, y - d.departY) > tolerance) d.glisse = true;
        if (trio.contains(id)) {
            // Un doigt du groupe a glissé : ce n'était pas un simple toucher, rien ne s'ouvre.
            if (Math.hypot(x - d.departX, y - d.departY) > tolerance * 4) trioFait = true;
            return;
        }
        if (id == paireA || id == paireB) {
            molette();
            return;
        }
        if (id == joystick) {
            float seuil = rayon * SEUIL;
            appuie(Touche.GAUCHE, x - joyX < -seuil);
            appuie(Touche.DROITE, x - joyX > seuil);
            appuie(Touche.AVANCER, y - joyY < -seuil);
            appuie(Touche.RECULER, y - joyY > seuil);
            // Peu poussé : on marche ; à fond : on court (avec un petit écart pour ne pas basculer sans arrêt).
            if (marcheProgressive) {
                float loin = (float) Math.hypot(x - joyX, y - joyY);
                boolean bouge = loin > seuil;
                boolean veut = bouge && (marche ? loin < rayon * .74f : loin < rayon * .6f);
                if (veut != marche) {
                    marche = veut;
                    pression(Touche.MARCHE);
                }
            }
            return;
        }
        if (d.utilise || d.endroit != Endroit.ECRAN || !d.glisse) return;
        // 1.2.9 : un glissé qui part de l'arc de sorts ne tourne pas la caméra et n'appuie sur rien :
        // au lever, gauche = page précédente, droite = page suivante.
        if (d.balayage || (glisseur == -1 && zoneSorts != null && zoneSorts.test(d.departX, d.departY))) {
            d.balayage = true;
            return;
        }
        if (glisseur == -1) {
            glisseur = id;
            sortie.glisser(d.departX, d.departY, true);
        }
        if (glisseur == id) sortie.survol(x, y);
    }

    private void molette() {
        Doigt a = doigts.get(paireA), b = doigts.get(paireB);
        if (a == null || b == null) return; // un des deux doigts est déjà levé
        float ecart = (float) Math.hypot(a.x - b.x, a.y - b.y), milieu = (a.y + b.y) / 2;
        if (geste == 0) {
            if (Math.abs(ecart - ecartDepart) > tolerance * 3) geste = 1;
            else if (Math.abs(milieu - milieuDepart) > tolerance * 3) geste = 2;
            else return;
        }
        float ecartement = geste == 1 ? ecart - ecartDepart : milieu - milieuDepart;
        int crans = (int) (ecartement / (tolerance * 4));
        if (crans == 0) return;
        sortie.molette((a.x + b.x) / 2, milieu, Math.max(-4, Math.min(4, crans)));
        if (geste == 1) ecartDepart = ecart;
        else milieuDepart = milieu;
    }

    /** Un doigt se lève. */
    public void leve(int id) {
        Doigt d = doigts.remove(id);
        if (d == null) return;
        if (id == paireA || id == paireB) paireA = paireB = -1;
        if (trio.contains(id)) {
            // Le premier doigt levé décide : trois doigts = sacs, quatre = carte (toucher bref, sans glisser).
            if (!trioFait) {
                trioFait = true;
                if (dernierTemps - trioPose < 700) pression(trio.size() >= 4 ? Touche.CARTE : Touche.SACS);
            }
            trio.remove(id);
            if (trio.isEmpty()) trioFait = false;
            majMaintenues();
            return;
        }
        if (id == quatrieme) {
            quatrieme = -1;
            touchers = 0;
            if (!d.glisse) pression(Touche.CARTE);
            majMaintenues();
            return;
        }
        if (d.balayage) {
            float dx = d.x - d.departX, dy = d.y - d.departY;
            if (Math.abs(dx) > tolerance * 3 && Math.abs(dx) > Math.abs(dy) * .7f)
                pression(dx > 0 ? Touche.PAGE_SUIV : Touche.PAGE_PREC);
            majMaintenues();
            return;
        }
        if (id == glisseur) {
            sortie.glisser(d.x, d.y, false);
            glisseur = -1;
        }
        if (id == joystick) {
            joystick = -1;
            for (Touche t : new Touche[]{Touche.AVANCER, Touche.RECULER, Touche.GAUCHE, Touche.DROITE}) appuie(t, false);
            // Joystick lâché : on repasse en course (la course auto et les autres déplacements restent normaux).
            if (marche) {
                marche = false;
                pression(Touche.MARCHE);
            }
        }
        if (!d.utilise && !d.glisse) {
            if (d.endroit == Endroit.ECRAN) {
                sortie.clic(d.x, d.y);
                compteToucher(d);
            }
            else if (!maintenu(d.endroit) && d.endroit != Endroit.JOYSTICK) pression(toucheDe(d.endroit));
        }
        majMaintenues();
    }

    /** Un toucher bref d'un doigt sur l'écran : rapide et au même endroit que le précédent, il compte. */
    private void compteToucher(Doigt d) {
        // 1.2.8 : plus de geste « 3 touchers = sacs, 4 = carte » (retiré à la demande).
        touchers = 0;
        if (true) return;
        if (zoneSorts != null && zoneSorts.test(d.x, d.y)) {
            touchers = 0;
            return;
        }
        boolean suite = touchers > 0 && d.pose - toucherPose < TOUCHERS_MS
                && Math.hypot(d.x - toucherX, d.y - toucherY) < tolerance * 4;
        touchers = suite ? touchers + 1 : 1;
        toucherPose = d.pose;
        toucherX = d.x;
        toucherY = d.y;
        toucherLeve = dernierTemps;
        if (touchers == 3) {
            sacsEnAttente = true;
            dernierGeste = dernierTemps;
        }
    }

    /** Un geste « 3 touchers » a commencé depuis cette heure (ou juste avant) : le clic en attente est annulé. */
    public boolean gesteDepuis(long t) { return dernierGeste >= t - 150; }

    /** Les boutons maintenus gardent leur touche tant qu'un doigt est dessus. */
    private void majMaintenues() {
        for (Endroit e : Endroit.values()) {
            if (!maintenu(e)) continue;
            boolean dessus = false;
            for (Doigt d : doigts.values()) if (d.endroit == e) dessus = true;
            appuie(toucheDe(e), dessus);
        }
    }

    /** Le jeu marche (selon l'appli). */
    public boolean enMarche() { return marche; }
    /** Le joystick gauche est tenu et pousse dans une direction. */
    public boolean joystickBouge() {
        return joystick != -1 && (enfoncees[Touche.AVANCER.ordinal()] || enfoncees[Touche.RECULER.ordinal()]
                || enfoncees[Touche.GAUCHE.ordinal()] || enfoncees[Touche.DROITE.ordinal()]);
    }
    /** Nanosecondes depuis la dernière touche « marcher / courir ». */
    public long depuisMarche() { return System.nanoTime() - marcheDepuis; }
    /** Le jeu n'est pas dans l'allure attendue : on renvoie la bascule (sans changer ce que l'appli veut). */
    public void corrigeMarche() { pression(Touche.MARCHE); }

    private void pression(Touche t) {
        if (t == null) return;
        if (t == Touche.MARCHE) marcheDepuis = System.nanoTime();
        sortie.touche(t, true);
        sortie.touche(t, false);
    }

    private void appuie(Touche t, boolean bas) {
        if (enfoncees[t.ordinal()] == bas) return;
        enfoncees[t.ordinal()] = bas;
        // Le jeu arrête la course automatique quand on avance ou recule (pas en pas de côté).
        if (bas && (t == Touche.AVANCER || t == Touche.RECULER)) course = false;
        sortie.touche(t, bas);
    }

    /** Tout lâcher (perte du focus, geste annulé par Android, changement de mode). */
    public void annule() {
        if (glisseur != -1) {
            Doigt d = doigts.get(glisseur);
            if (d != null) sortie.glisser(d.x, d.y, false);
        }
        doigts.clear();
        trio.clear();
        sacsEnAttente = false;
        touchers = 0;
        quatrieme = -1;
        trioFait = false;
        if (marche) {
            marche = false;
            pression(Touche.MARCHE);
        }
        joystick = glisseur = paireA = paireB = -1;
        for (Touche t : Touche.values()) appuie(t, false);
    }
}
