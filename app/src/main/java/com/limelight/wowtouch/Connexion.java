package com.limelight.wowtouch;

import android.app.Activity;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.FrameLayout;

/** StreamTouch 1.1.18 : l'écran de connexion au PC (le portail animé), à la place de la petite fenêtre d'attente. */
public final class Connexion extends FrameLayout {
    private final Portail portail;
    private final Button annuler;
    private boolean fini;

    private Connexion(Activity a, String message) {
        super(a);
        float dp = a.getResources().getDisplayMetrics().density;
        setBackgroundColor(0xFF05080F);
        setClickable(true);
        portail = new Portail(a);
        portail.dire(message);
        addView(portail, new LayoutParams(-1, -1));
        annuler = new Button(a);
        annuler.setText(android.R.string.cancel);
        annuler.setAllCaps(false);
        try { Parure.theme(a); Parure.habiller(annuler, dp); } catch (Throwable ignore) {}
        annuler.setOnClickListener(v -> a.finish());
        LayoutParams place = new LayoutParams(-2, Math.round(46 * dp), Gravity.BOTTOM | Gravity.END);
        place.setMargins(0, 0, Math.round(24 * dp), Math.round(20 * dp));
        addView(annuler, place);
    }

    /** À appeler après setContentView, sur le fil de l'écran. */
    public static Connexion afficher(Activity a, String message) {
        Connexion c = new Connexion(a, message);
        a.addContentView(c, new ViewGroup.LayoutParams(-1, -1));
        return c;
    }

    public void setMessage(String message) { if (!fini) portail.dire(message); }

    /** Tout de suite (erreur, départ) : un message suit. */
    public void dismiss() {
        fini = true;
        if (getParent() instanceof ViewGroup) ((ViewGroup) getParent()).removeView(this);
    }

    /** Le stream est là : le portail s'ouvre puis s'efface ; les doigts passent déjà au jeu. */
    public void ouvrir() {
        if (fini) return;
        fini = true;
        setClickable(false);
        annuler.setVisibility(GONE);
        portail.ouvrir();
        animate().alpha(0f).setStartDelay(550).setDuration(450).withEndAction(this::dismiss).start();
    }
}
