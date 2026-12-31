# Azeroth Portal

**Play World of Warcraft on your Android phone, streamed from your PC, with touch controls made for it.**
Made in Rappace · version 1.2.0 · [Français plus bas](#français)

*Azeroth Portal is the new name of StreamTouch. It installs over it and keeps your PC and settings. The WoW addon is still called Streaming Touch.*

**New here? Read the [step-by-step guide](GUIDE.md)**: Sunshine on the PC, Azeroth Portal on the phone, Tailscale to play away
from home, the Magic Packet to turn the PC on remotely, and the WoW addon.

Azeroth Portal is an Android game-streaming app built on [Moonlight](https://moonlight-stream.org). Your PC runs the game and
[Sunshine](https://github.com/LizardByte/Sunshine); your phone shows the picture and becomes the controller. It is designed to go
with the WoW addon **Streaming Touch**, which adds the spell ring and on-screen helpers inside the game.

## Screenshots

| | |
| --- | --- |
| ![Astrolabe round menu](captures/addon3-1-menu-astrolabe.jpg) | ![Spell arc and Misc bar](captures/addon3-2-arc-et-divers.jpg) |
| Astrolabe round menu: every game window in one tap | Spell arc with second-spell medals, and the Misc bar open |
| ![In combat](captures/addon3-3-combat-second-sort.jpg) | ![XP per hour](captures/addon3-4-menu-xp-heure.jpg) |
| In combat: second spell on hold, out-of-range spells ringed in red | XP per hour and time to next level |
| ![Unit frames and minimap](captures/addon3-5-cadres-familier.jpg) | ![Swiss PC keyboard with voice typing](captures/07-clavier-suisse.jpg) |
| Blizzard frames with numbers and %, astrolabe minimap | Swiss PC keyboard with voice typing |
| ![The app's command wheel](captures/08-commandes-appli.jpg) | ![App: on-screen buttons](captures/16-appli-boutons.jpg) |
| The app's command wheel | App: on-screen buttons |
| ![App: start mode and keyboard](captures/17-appli-clavier.jpg) | ![App: sticks and buttons size](captures/18-appli-joysticks.jpg) |
| App: start mode and keyboard | App: sticks and buttons size |

## Features

| Part | What it does |
| --- | --- |
| Touch controls | Move stick (tap: Use, double tap: auto run), camera stick (tap: target, double tap: jump). The rest of the screen is a mouse: tap = click, hold = right click, drag, two fingers = scroll wheel. |
| Buttons | Esc, Map, Bags, Menu, Target (hold: nearest corpse), Use, Jump / Dive, Keyboard (hold: round menu), Professions, Talents, Layer 2. Each one can be moved, hidden and restyled (shape, color, icon). |
| Look | Medieval gold-and-leather theme: bevelled gold frames, stitched leather, embossed golden RPG icons. |
| Round menu | Controller / touch mode, buttons, move controls, settings, auto run, dive, Shift / Ctrl / Alt for the next press, guide, about. |
| Picture | Looks computed by the phone, live (the PC and the game are not touched). **Divine**: sharpening, local clarity, automatic exposure in dark scenes, soft glow around lights, rich colours. Also Sharp, Fairytale and Dark, optional edge smoothing, and your own sliders. |
| Super Resolution | A smaller stream is scaled back up with Snapdragon Game Super Resolution: lighter stream, sharp picture. See the [guide](GUIDE.md#9-a-better-picture-looks-and-super-resolution). |
| Camera and arc | Camera by drag, speed slider; two fingers = camera. Swipe left or right on the addon's spell arc to change page. Walk / run stays in sync with the game. Controls fade to 15 % after 4 s without touching. |
| Modes | Touch mode or controller mode (only Esc and Keyboard on screen). Choose which one starts in Settings. |
| Keyboard | Auto: the Swiss PC keyboard of the app when the phone is set to Switzerland, otherwise your phone keyboard in your own language. |
| Languages | English, and French when the phone is in French. Adding a language = translating one text file (`app/src/main/res/values/st_textes.xml`). |

## What you need

- A Windows PC with World of Warcraft and [Sunshine](https://github.com/LizardByte/Sunshine) (or NVIDIA GameStream).
- The WoW addon **Streaming Touch** in `Interface/AddOns` (recommended).
- An Android 8.0 or newer phone (64-bit ARM).

## Install

1. Download `Azeroth-Portail-v1.2.0.apk` from the **Releases** page and install it.
2. Open Azeroth Portal, add your PC and pair it with Sunshine, like any Moonlight client.
3. Start a stream: the touch controls appear over the game. Open the round menu (Menu button, or hold Keyboard) for the guide and settings.

### Optional: start WoW automatically (character screen)

Add an app named **WoW** in Sunshine (Web UI → Applications → Add), with this **Command**:

```
powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\path\to\sunshine\lancer_wow.ps1"
```

and **Auto-detach** turned off. The script [`sunshine/lancer_wow.ps1`](sunshine/lancer_wow.ps1) asks Battle.net to start
WoW: Forever (Battle.net logs you in up to the character screen), waits for Battle.net if it was closed, never opens a second
WoW, and ends the session when you close the game. In Azeroth Portal, long press **WoW** → "Create shortcut" to get a
"WoW" icon in your app list. For a PC that starts without a password, see Windows "netplwiz".

### Optional: Rappace's WoW interface layout

The file [`reglages-wow/disposition-mode-edition.txt`](reglages-wow/disposition-mode-edition.txt) is the Edit Mode layout
(bars, frames, minimap) used with Azeroth Portal. To use it: copy the whole text, then in WoW press Esc > Edit Mode >
layout menu > **Import**, paste it and give it a name. Nothing changes in your game unless you import it yourself.

### Optional: Rappace's Streaming Touch settings

The addon (version 2.4 or newer) can export and import its settings as text: `/stouch` > **Commands** tab >
**Export my settings** / **Import settings**. The file
[`streaming-touch-papa-rapace.txt`](https://github.com/RappaceFer/StreamingTouch/blob/main/reglages/streaming-touch-papa-rapace.txt) holds the settings of Papa Rapace
(spell arc, round menu, chat, bars). Copy the whole text, open **Import settings**, paste it and press **Import**: the
character's Streaming Touch settings are replaced and the interface reloads. On another class, the arc layout is kept and the
spells are the ones suggested for your class. These are also the addon's default settings for a new character.

## WoW addon: Streaming Touch

The addon has its own repository: [**StreamingTouch**](https://github.com/RappaceFer/StreamingTouch) (MIT license, written from scratch, no other addon needed).
It is also on [CurseForge](https://www.curseforge.com/wow/addons/streaming-touch).

- **Spell arc** around the camera joystick: 8 buttons per page, pages that follow combat, stances and forms.
- **A second spell on every button**, on a round medal at the top: tap the medal or hold the button. Ready-made pairs for every class.
- **New spells and traps place themselves** on the arc when you learn them. Drag a spell from the spellbook onto a button, or onto a medal to make it the second spell.
- Cooldowns grey the icon and flash when ready; out-of-range spells ringed in red. With the app, swipe left or right on the arc to change page.
- **Traps**: one button opens them all in a curved fan. **Pet**: Attack and offensive pet spells auto target; health bar flashes under 40 %.
- **Astrolabe round menu** with every game window, XP per hour and time to next level.
- **Misc bar** for food, potions, bandages, aspects, tracking and pet commands.
- **Minimap** frame styles (classic, astrolabe, watch, halo); addon icons show when your finger passes over the map.
- **Blizzard unit frames** with numbers and %, level inside the frame, Elite / Rare / Boss mark.
- **Touch bag and bank** with exactly Blizzard's clicks; movable Blizzard windows; maximum camera distance.

1. Install it with the CurseForge app, or download the latest zip from [CurseForge](https://www.curseforge.com/wow/addons/streaming-touch).
2. Unzip it into `World of Warcraft/_forever_/Interface/AddOns`, so you get `AddOns/StreamingTouch`.
3. Start the game. Settings: minimap button or `/stouch`.

## Build from source

Requirements: JDK 17, Android SDK (compileSdk 37) and NDK 29.0.14206865. Clone with submodules (`git clone --recursive`).

```
./gradlew assemblePubliqueDebug          # test build, debug-signed
./gradlew assemblePubliquePublication    # release build, needs your own keystore.properties
```

`keystore.properties` (not in the repository) gives `storeFile`, `storePassword`, `keyAlias` and `keyPassword` of your own key.
Please keep your own application ID if you publish a fork.

## Credits and license

- **Azeroth Portal** touch layer, round menu, keyboards, theme and settings: written for Rappace (package `com.limelight.wowtouch`).
- **Streaming engine:** Moonlight for Android by Cameron Gutman and contributors, GPL-3.0. The original Moonlight readme is in `README-Moonlight.md`.
- **Icons:** [game-icons.net](https://game-icons.net) by Lorc, Delapouite, Caro Asercion and sbed, CC BY 3.0; gold and relief added by the app.
  The full list of icons and authors is in `app/src/main/assets/wowtouch/licenses/GameIcons-CC-BY-3.0.txt`.
- **Super Resolution:** [Snapdragon Game Super Resolution](https://github.com/SnapdragonStudios/snapdragon-gsr) © Qualcomm Innovation Center, BSD 3-Clause license
  (full text in `app/src/main/assets/wowtouch/licenses/Snapdragon-GSR-BSD-3.txt`).
- **App icon:** artwork provided by Rappace.

Azeroth Portal is free software under the **GNU GPL v3** (see `LICENSE.txt`), like Moonlight it is built on.
The touch layer (sticks, buttons, keyboards, round menu, settings: the files listed in [`LICENSE-MIT-couche-tactile.txt`](LICENSE-MIT-couche-tactile.txt))
is also available under the **MIT License**, so other projects can reuse it.
It is an unofficial project, not affiliated with Moonlight, game-icons.net or Blizzard Entertainment.
World of Warcraft is a trademark of Blizzard Entertainment.

---

## Français

*Azeroth Portail est le nouveau nom de StreamTouch. Il s'installe par-dessus et garde ton PC et tes réglages. L'addon WoW s'appelle toujours Streaming Touch.*

**Pour commencer, lis le [guide pas à pas](GUIDE-FR.md)** : Sunshine sur le PC, Azeroth Portail sur le téléphone, Tailscale pour
jouer hors de chez toi, le Magic Packet pour allumer le PC à distance, et l'addon WoW.

**Azeroth Portail** permet de jouer à World of Warcraft sur un téléphone Android : le PC fait tourner le jeu et
[Sunshine](https://github.com/LizardByte/Sunshine), le téléphone affiche l'image et devient la manette. L'appli est construite sur
[Moonlight](https://moonlight-stream.org) et va avec l'addon WoW **Streaming Touch**.

- **Commandes tactiles** : joystick de déplacement, joystick caméra, l'écran comme une souris, et des boutons que l'on place, cache et habille à son goût.
- **Style or et cuir**, menu rond, guide intégré, mode tactile ou mode manette au choix.
- **Image** calculée par le téléphone, sans toucher au PC ni au jeu : ambiance **Divin** (netteté, clarté, exposition automatique, halo des lumières, couleurs riches). Aussi Net, Féerique et Sombre, un lissage des bords au choix, et tes propres curseurs.
- **Super Résolution** : un stream plus petit, remis en grand et net par le téléphone (voir le [guide](GUIDE-FR.md#9-une-image-plus-belle--ambiances-et-super-résolution)).
- **Caméra** au glisser avec curseur de vitesse, deux doigts = caméra ; glisse à gauche ou à droite sur l'arc de l'addon pour changer de page ; marche / course toujours synchro ; commandes qui s'effacent après 4 s sans toucher.
- **Clavier** : le clavier suisse de l'appli en Suisse, sinon le clavier du téléphone dans ta langue.
- **Langues** : français si le téléphone est en français, anglais sinon.

Captures d'écran : voir plus haut (dossier `captures/`).

**Installer :** télécharge `Azeroth-Portail-v1.2.0.apk` dans **Releases**, installe-le, ajoute ton PC et associe-le à Sunshine,
puis lance un stream. Le menu rond (bouton Menu, ou maintenir Clavier) donne le guide et les réglages.

**Lancer WoW tout seul (écran des personnages, facultatif) :** dans Sunshine, ajoute une appli **WoW** avec la commande
`powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\chemin\vers\sunshine\lancer_wow.ps1"`
et « Auto-detach » désactivé. Le script [`sunshine/lancer_wow.ps1`](sunshine/lancer_wow.ps1) fait lancer WoW: Forever par
Battle.net (connexion jusqu'à l'écran des personnages), attend Battle.net s'il était fermé, n'ouvre jamais un deuxième WoW et
termine la session quand tu fermes le jeu. Dans Azeroth Portail, appui long sur **WoW** → « Créer un raccourci » : une icône
« WoW » apparaît dans la liste des applis.

**Disposition d'interface WoW (facultatif) :** le fichier [`reglages-wow/disposition-mode-edition.txt`](reglages-wow/disposition-mode-edition.txt)
contient la disposition du Mode Édition (barres, cadres, mini-carte) utilisée avec Azeroth Portail. Copie tout le texte, puis dans WoW :
Échap > Mode Édition > menu des dispositions > **Importer**, colle-le et donne-lui un nom. Rien ne change dans ton jeu
tant que tu ne l'importes pas toi-même.

**Réglages Streaming Touch de Rappace (facultatif) :** l'addon (2.4 ou plus récent) sait exporter et importer ses réglages en texte :
`/stouch` > onglet **Commandes** > **Exporter mes réglages** / **Importer des réglages**. Le fichier
[`streaming-touch-papa-rapace.txt`](https://github.com/RappaceFer/StreamingTouch/blob/main/reglages/streaming-touch-papa-rapace.txt) contient les réglages de Papa Rapace
(arc de sorts, menu rond, chat, barres). Copie tout le texte, ouvre **Importer des réglages**, colle-le et appuie sur **Importer** :
les réglages de Streaming Touch du personnage sont remplacés et l'interface se recharge. Sur une autre classe, la disposition de l'arc
est gardée et les sorts sont ceux conseillés pour ta classe. Ce sont aussi les réglages de base de l'addon pour un nouveau personnage.

**Addon WoW Streaming Touch :** il a son propre dépôt, [**StreamingTouch**](https://github.com/RappaceFer/StreamingTouch) (licence MIT, écrit de zéro, aucun autre
addon nécessaire) et sur [CurseForge](https://www.curseforge.com/wow/addons/streaming-touch). Installe-le avec l'appli CurseForge, ou télécharge
le dernier zip sur CurseForge et dézippe-le dans `World of Warcraft/_forever_/Interface/AddOns`. Réglages : bouton de la mini-carte ou `/stouch`.
Arc de sorts à 8 boutons avec un **second sort sur chaque médaille**, sorts et pièges posés tout seuls, glisser-déposer depuis le grimoire,
**pièges en éventail**, familier avec ciblage auto, **menu rond astrolabe** avec l'XP par heure, barre **Divers**, **mini-carte** à styles,
**cadres de Blizzard** avec chiffres et %, **sac et banque** tactiles, fenêtres déplaçables.

Logiciel libre sous licence **GPL v3**, comme Moonlight. La couche tactile (joysticks, boutons, claviers, menu rond, réglages : les fichiers listés dans
[`LICENSE-MIT-couche-tactile.txt`](LICENSE-MIT-couche-tactile.txt)) est aussi disponible sous **licence MIT**, pour que d'autres projets puissent la reprendre. Projet non officiel, sans lien avec Blizzard Entertainment.
Made in Rappace.
