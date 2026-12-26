package com.limelight.wowtouch;
import android.content.Context;
import android.content.SharedPreferences;
import android.preference.PreferenceManager;
/** Streaming Touch, Made in Rappace : les réglages des commandes tactiles (mêmes clés qu'avant, rien n'est perdu). */
public final class TouchConfig {
    private TouchConfig() {}
    private static SharedPreferences prefs(Context c) { return PreferenceManager.getDefaultSharedPreferences(c); }
    /** La case « Commandes tactiles Streaming Touch » des paramètres de l'appli. */
    public static boolean tactileActif(Context c) { return prefs(c).getBoolean("wow_touch_enabled", true); }

    // V0.2: independent visual settings, and normalized per-control positions.
    private static float bound(float v,float lo,float hi){ return Math.max(lo,Math.min(hi,v)); }

    /**
     * 1.2 : deux dispositions, une pour le téléphone et une pour la tablette, choisies toutes seules
     * (écran d'au moins 600 dp de large dans son plus petit côté = tablette). Places et tailles des
     * boutons, joysticks et clavier. Sur une tablette jamais réglée : on part de la disposition du téléphone.
     */
    public static boolean tablette(Context c){ return c.getResources().getConfiguration().smallestScreenWidthDp >= 600; }
    private static String pk(Context c,String k){ return tablette(c) ? "tab_"+k : k; }
    private static float getF(Context c,String k,float def){
        SharedPreferences p=prefs(c); String t=pk(c,k);
        return p.contains(t) ? p.getFloat(t,def) : p.getFloat(k,def);
    }
    private static void putF(Context c,String k,float v){ prefs(c).edit().putFloat(pk(c,k),v).apply(); }
    /** 1.2 : moins d'images par seconde quand le téléphone chauffe (au lancement du jeu). */
    /** 1.2.5 : vitesse du joystick caméra, en % (50 à 300). */
    public static int vitesseCamera(Context c){ return Math.round(bound(prefs(c).getInt("st_cam_vitesse",100),50,300)); }
    public static void setVitesseCamera(Context c,int v){ prefs(c).edit().putInt("st_cam_vitesse",Math.round(bound(v,50,300))).apply(); }
    public static boolean limiteChaleur(Context c){ return prefs(c).getBoolean("st_limite_chaleur",true); }
    public static void setLimiteChaleur(Context c,boolean v){ prefs(c).edit().putBoolean("st_limite_chaleur",v).apply(); }
    /** 1.1.18 : glisser sur l'arc de sorts change de page. Coupé, le doigt glisse normalement (objets, caméra). */
    public static boolean balayageArc(Context c){ return prefs(c).getBoolean("st_balayage_arc",true); }
    public static void setBalayageArc(Context c,boolean v){ prefs(c).edit().putBoolean("st_balayage_arc",v).apply(); }
    /** 1.1.18 : petites icônes des gestes sur les deux joysticks. */
    public static boolean iconesJoysticks(Context c){ return prefs(c).getBoolean("st_icones_joysticks",false); }
    public static void setIconesJoysticks(Context c,boolean v){ prefs(c).edit().putBoolean("st_icones_joysticks",v).apply(); }
    /** 1.2 : le joystick gauche dose la vitesse (peu poussé = marcher). */
    public static boolean marcheProgressive(Context c){ return prefs(c).getBoolean("st_marche_progressive",true); }
    public static void setMarcheProgressive(Context c,boolean v){ prefs(c).edit().putBoolean("st_marche_progressive",v).apply(); }
    public static int getKeyboardOpacity(Context c) {return prefs(c).getInt("touch_keyboard_opacity",30);}
    public static void setKeyboardOpacity(Context c,int v){prefs(c).edit().putInt("touch_keyboard_opacity",Math.round(bound(v,0,100))).apply();}
    public static float getKeyboardScale(Context c){return bound(getF(c,"touch_keyboard_size",1.0f),.65f,1.4f);}
    public static void setKeyboardScale(Context c,float v){putF(c,"touch_keyboard_size",bound(v,.65f,1.4f));}
    public static float getKeyboardX(Context c){return getF(c,"touch_keyboard_x",-1);}
    public static float getKeyboardY(Context c){return getF(c,"touch_keyboard_y",-1);}
    public static void setKeyboardPosition(Context c,float x,float y){
        putF(c,"touch_keyboard_x",bound(x,0,1));
        putF(c,"touch_keyboard_y",bound(y,0,1));
    }
    public static int getControlsOpacity(Context c){return prefs(c).getInt("touch_controls_opacity",100);}
    public static void setControlsOpacity(Context c,int v){prefs(c).edit().putInt("touch_controls_opacity",Math.round(bound(v,0,100))).apply();}
    public static float getStickScale(Context c){return bound(getF(c,"touch_stick_size",1.0f),.5f,2.0f);}
    public static void setStickScale(Context c,float v){putF(c,"touch_stick_size",bound(v,.5f,2.0f));}
    public static float getCameraStickScale(Context c){return bound(getF(c,"touch_camera_stick_size",1.0f),.5f,2.0f);}
    public static void setCameraStickScale(Context c,float v){putF(c,"touch_camera_stick_size",bound(v,.5f,2.0f));}
    public static int getStickOpacity(Context c){return prefs(c).getInt("touch_stick_opacity",100);}
    public static void setStickOpacity(Context c,int v){prefs(c).edit().putInt("touch_stick_opacity",Math.round(bound(v,0,100))).apply();}
    public static int getMoveStickOpacity(Context c){return prefs(c).getInt("touch_move_stick_opacity",getStickOpacity(c));}
    public static void setMoveStickOpacity(Context c,int v){prefs(c).edit().putInt("touch_move_stick_opacity",Math.round(bound(v,0,100))).apply();}
    public static int getCameraStickOpacity(Context c){return prefs(c).getInt("touch_camera_stick_opacity",getStickOpacity(c));}
    public static void setCameraStickOpacity(Context c,int v){prefs(c).edit().putInt("touch_camera_stick_opacity",Math.round(bound(v,0,100))).apply();}
    public static boolean isControlEnabled(Context c,int i){return prefs(c).getBoolean("touch_control_visible_"+i,true);}
    // 1.1.12 : la taille de chaque bouton (en plus de la taille de tous les boutons).
    public static float getControlScale(Context c,int i){return bound(getF(c,"touch_control_scale_"+i,1.0f),.5f,2.0f);}
    public static void setControlScale(Context c,int i,float v){putF(c,"touch_control_scale_"+i,bound(v,.5f,2.0f));}
    public static void setControlEnabled(Context c,int i,boolean enabled){prefs(c).edit().putBoolean("touch_control_visible_"+i,enabled).apply();}
    public static int getButtonOpacity(Context c){return prefs(c).getInt("touch_button_opacity",100);}
    public static void setButtonOpacity(Context c,int v){prefs(c).edit().putInt("touch_button_opacity",Math.round(bound(v,0,100))).apply();}
    public static float getButtonScale(Context c){return bound(getF(c,"touch_button_size",1.0f),.7f,1.5f);}
    public static void setButtonScale(Context c,float v){putF(c,"touch_button_size",bound(v,.7f,1.5f));}
    public static float getControlX(Context c,int index){return getF(c,"touch_control_"+index+"_x",-1f);}
    public static float getControlY(Context c,int index){return getF(c,"touch_control_"+index+"_y",-1f);}
    public static void setControlPosition(Context c,int index,float x,float y){
        putF(c,"touch_control_"+index+"_x",bound(x,0,1));
        putF(c,"touch_control_"+index+"_y",bound(y,0,1));
    }
    /** Quel clavier ouvre le bouton Clavier : auto (selon le pays du téléphone), le suisse de l'appli, ou celui du téléphone. */
    public static final int CLAVIER_AUTO = 0, CLAVIER_SUISSE = 1, CLAVIER_TELEPHONE = 2;
    public static int getClavierChoix(Context c) {
        SharedPreferences p = prefs(c);
        if (!p.contains("touch_keyboard_mode")) {
            // Première fois : une appli déjà installée avant (mise à jour) garde le clavier suisse qu'elle avait.
            int choix = CLAVIER_AUTO;
            try {
                android.content.pm.PackageInfo info = c.getPackageManager().getPackageInfo(c.getPackageName(), 0);
                if (info.lastUpdateTime > info.firstInstallTime) choix = CLAVIER_SUISSE;
            } catch (Exception ignore) {
                // Sans information, on reste en auto.
            }
            p.edit().putInt("touch_keyboard_mode", choix).apply();
            return choix;
        }
        return p.getInt("touch_keyboard_mode", CLAVIER_AUTO);
    }
    public static void setClavierChoix(Context c, int choix) { prefs(c).edit().putInt("touch_keyboard_mode", choix).apply(); }
    /** Vrai si le bouton Clavier doit ouvrir le clavier suisse de l'appli. */
    public static boolean clavierSuisse(Context c) {
        int choix = getClavierChoix(c);
        if (choix == CLAVIER_AUTO) return "CH".equalsIgnoreCase(java.util.Locale.getDefault().getCountry());
        return choix == CLAVIER_SUISSE;
    }
    /** Le mode au lancement du jeu : tactile (par défaut) ou manette. */
    public static boolean demarrageManette(Context c) {
        SharedPreferences p = prefs(c);
        if (!p.getBoolean("st_demarrage_tactile_v2", false)) {
            // Une seule fois : tout le monde repart en mode tactile au lancement (on peut rechoisir dans le Grimoire).
            p.edit().putBoolean("touch_start_controller", false).putBoolean("st_demarrage_tactile_v2", true).apply();
            return false;
        }
        return p.getBoolean("touch_start_controller", false);
    }
    public static void setDemarrageManette(Context c, boolean v) { prefs(c).edit().putBoolean("touch_start_controller", v).apply(); }
    /** Double tap sur l'écran : 0 = double-clic gauche, 1 = clic droit, 2 = rien de spécial (deux clics). */
    public static final int DOUBLE_CLIC = 0, DOUBLE_DROIT = 1, DOUBLE_RIEN = 2;
    public static int doubleTap(Context c) { return prefs(c).getInt("touch_double_tap", DOUBLE_CLIC); }
    public static void setDoubleTap(Context c, int v) { prefs(c).edit().putInt("touch_double_tap", v).apply(); }
    public static void resetControlPositions(Context c){
        SharedPreferences.Editor e=prefs(c).edit();
        for(int i=-2;i<20;i++){e.remove(pk(c,"touch_control_"+i+"_x"));e.remove(pk(c,"touch_control_"+i+"_y"));}
        e.apply();
    }
}
