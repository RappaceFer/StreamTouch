package com.limelight.wowtouch;

import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.BatteryManager;
import android.os.Build;
import android.os.PowerManager;

/**
 * Streaming Touch 1.2 : l'état du téléphone (batterie, température, chaleur selon Android).
 * Sert au Grimoire (page Session) et à la limite d'images quand le téléphone chauffe.
 */
public final class Appareil {
    private Appareil() {}

    private static Intent etat(Context c) {
        try {
            return c.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
        } catch (Exception e) {
            return null;
        }
    }

    /** Batterie en %, ou -1. */
    public static int batterie(Context c) {
        Intent i = etat(c);
        if (i == null) return -1;
        int niveau = i.getIntExtra(BatteryManager.EXTRA_LEVEL, -1), max = i.getIntExtra(BatteryManager.EXTRA_SCALE, 100);
        return niveau < 0 || max <= 0 ? -1 : Math.round(niveau * 100f / max);
    }

    /** Température de la batterie en °C, ou NaN. */
    public static float temperature(Context c) {
        Intent i = etat(c);
        if (i == null) return Float.NaN;
        int t = i.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Integer.MIN_VALUE);
        return t == Integer.MIN_VALUE ? Float.NaN : t / 10f;
    }

    public static boolean enCharge(Context c) {
        Intent i = etat(c);
        return i != null && i.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0;
    }

    /** Chaleur selon Android (0 = rien … 6 = arrêt), ou -1 si le téléphone ne le dit pas. */
    public static int thermique(Context c) {
        if (Build.VERSION.SDK_INT < 29) return -1;
        try {
            PowerManager pm = (PowerManager) c.getSystemService(Context.POWER_SERVICE);
            return pm == null ? -1 : pm.getCurrentThermalStatus();
        } catch (Exception e) {
            return -1;
        }
    }

    /** Le téléphone chauffe : Android le dit (« sévère » ou plus), ou la batterie dépasse 43 °C. */
    public static boolean chaud(Context c) {
        int t = thermique(c);
        if (t >= 3) return true;
        float temp = temperature(c);
        return !Float.isNaN(temp) && temp >= 43f;
    }

    /** Une ligne lisible : « Batterie 78 % (en charge) · 38,5 °C · normal ». */
    public static String resume(Context c) {
        StringBuilder s = new StringBuilder();
        int b = batterie(c);
        if (b >= 0) {
            s.append(Traduction.texte(c, "Batterie ", "Battery ")).append(b).append(" %");
            if (enCharge(c)) s.append(Traduction.texte(c, " (en charge)", " (charging)"));
        }
        float t = temperature(c);
        if (!Float.isNaN(t)) {
            if (s.length() > 0) s.append("  ·  ");
            s.append(String.format(java.util.Locale.FRANCE, "%.1f °C", t));
        }
        int th = thermique(c);
        if (th >= 0) {
            String[] fr = {"normal", "tiède", "chaud", "très chaud", "brûlant", "urgence", "arrêt"};
            String[] en = {"normal", "warm", "hot", "very hot", "burning", "emergency", "shutdown"};
            int k = Math.min(th, fr.length - 1);
            if (s.length() > 0) s.append("  ·  ");
            s.append(Traduction.texte(c, fr[k], en[k]));
        }
        return s.length() == 0 ? Traduction.texte(c, "État inconnu", "Unknown state") : s.toString();
    }
}
