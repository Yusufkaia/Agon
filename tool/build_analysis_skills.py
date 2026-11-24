#!/usr/bin/env python3
"""Builds assets/content/analysis_skills.json (AI Analiz skill catalogue).

Edit the tables below, then run:  python3 tool/build_analysis_skills.py
Each skill: recording guide, scored phases (weights sum to 1), on-device metrics with a
target range (DRAFT — to be checked with a coach in phase A5) and 4 style profiles.
Text fields are {tr, en, de}.
"""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets/content/analysis_skills.json"


def t(tr, en, de):
    return {"tr": tr, "en": en, "de": de}


# Shared recording guides
SIDE = t("Yandan çek, 4–6 metre uzaktan; tüm vücudun kadrajda olsun.",
         "Film from the side, 4–6 m away; keep your whole body in frame.",
         "Von der Seite filmen, 4–6 m Abstand; ganzer Körper im Bild.")
STEADY = t("Telefonu sabit tut (tripod ya da bir arkadaş); zoom yapma.",
           "Keep the phone still (tripod or a friend); don't zoom.",
           "Handy ruhig halten (Stativ oder Freund); nicht zoomen.")
LIGHT = t("Gün ışığında ya da iyi aydınlatılmış salonda çek; kadrajda yalnız sen ol.",
          "Use daylight or a well-lit hall; only you in the frame.",
          "Bei Tageslicht oder in gut beleuchteter Halle; nur du im Bild.")
BALL = t("Topun ilk 1–2 metrelik uçuşu da görünsün.",
         "Keep the first 1–2 m of the ball's flight in view.",
         "Die ersten 1–2 m des Ballflugs sollten sichtbar sein.")

PH = {  # reusable phase names
    "approach": t("Yaklaşma", "Approach", "Anlauf"),
    "plant": t("Destek ayağı", "Plant foot", "Standbein"),
    "contact": t("Temas", "Contact", "Treffpunkt"),
    "follow": t("Takip", "Follow-through", "Durchschwung"),
    "stance": t("Duruş", "Stance", "Stand"),
    "load": t("Yüklenme", "Load", "Ausholen"),
    "release": t("Bırakış", "Release", "Abwurf"),
    "jump": t("Sıçrayış", "Take-off", "Absprung"),
    "toss": t("Top atma", "Toss", "Ballwurf"),
    "trophy": t("Kupa pozisyonu", "Trophy position", "Trophäenhaltung"),
    "swing": t("Vuruş", "Swing", "Schlag"),
    "prep": t("Hazırlık", "Preparation", "Vorbereitung"),
    "platform": t("Platform", "Platform", "Plattform"),
    "landing": t("İniş", "Landing", "Landung"),
    "head": t("Baş ve bakış", "Head & eyes", "Kopf & Blick"),
}


def phases(*ids_weights):
    return [{"id": i, "title": PH[i], "weight": w} for i, w in ids_weights]


def m(mid, title, unit, lo, hi):
    return {"id": mid, "title": title, "unit": unit, "lo": lo, "hi": hi}


def prof(pid, title, text):
    return {"id": pid, "title": title, "text": text}


KNEE = t("Destek dizi açısı", "Plant-knee angle", "Standbein-Kniewinkel")
TRUNK = t("Gövde eğimi", "Trunk lean", "Oberkörperneigung")
STEPS = t("Yaklaşma adımı", "Approach steps", "Anlaufschritte")
ELBOW = t("Dirsek açısı", "Elbow angle", "Ellbogenwinkel")
RELEASE_T = t("Bırakış süresi", "Release time", "Abwurfzeit")
JUMP_H = t("Sıçrayış yüksekliği", "Jump height", "Sprunghöhe")
CONTACT_H = t("Temas yüksekliği", "Contact height", "Treffhöhe")
KNEE_BEND = t("Diz bükümü", "Knee bend", "Kniebeugung")

SKILLS = [
    # ⚽ Football
    dict(id="football.free_kick", sport="football", icon="sports_soccer", min=2, max=15,
         title=t("Frikik", "Free kick", "Freistoß"),
         guide=[SIDE, BALL, STEADY],
         phases=phases(("approach", .2), ("plant", .3), ("contact", .35), ("follow", .15)),
         metrics=[m("plant_knee", KNEE, "°", 135, 155), m("trunk_lean", TRUNK, "°", 5, 15), m("approach_steps", STEPS, "", 3, 6)],
         profiles=[prof("power", t("Güç vurucusu", "Power striker", "Kraftschütze"),
                        t("Topun ortasına bilekle sert vuruyorsun; kalecinin tepki süresini azaltırsın.",
                          "You strike through the middle with a locked ankle — less reaction time for the keeper.",
                          "Du triffst die Ballmitte mit festem Sprunggelenk — weniger Reaktionszeit für den Torwart.")),
                   prof("placer", t("Plase ustası", "Placer", "Platzierer"),
                        t("Hız yerine köşeyi seçiyorsun; yaklaşman sakin, temasın temiz.",
                          "You pick the corner over pace; calm approach, clean contact.",
                          "Du wählst die Ecke statt Tempo; ruhiger Anlauf, sauberer Kontakt.")),
                   prof("curler", t("Falso sanatçısı", "Curler", "Effetkünstler"),
                        t("Topun yanına iç üstle vuruyorsun; top barajın üstünden kıvrılıyor.",
                          "You hit the side of the ball with the instep — it bends over the wall.",
                          "Du triffst die Ballseite mit dem Innenrist — er dreht sich über die Mauer.")),
                   prof("knuckle", t("Knuckleball denemesi", "Knuckleball try", "Flatterball-Versuch"),
                        t("Dönmeyen, havada titreyen top arıyorsun; temas noktası kritik.",
                          "You're after a spinless, wobbling ball — the contact point is everything.",
                          "Du suchst den drallfreien Flatterball — der Treffpunkt ist alles."))]),
    dict(id="football.penalty", sport="football", icon="sports_soccer", min=2, max=12,
         title=t("Penaltı", "Penalty", "Elfmeter"),
         guide=[t("Arkadan ve hafif çapraz çek; kale de kadrajda olsun.", "Film from behind, slightly angled; keep the goal in frame.",
                  "Von hinten, leicht schräg filmen; Tor im Bild."), STEADY, LIGHT],
         phases=phases(("approach", .25), ("head", .2), ("plant", .2), ("contact", .35)),
         metrics=[m("plant_knee", KNEE, "°", 135, 155), m("approach_steps", STEPS, "", 3, 7), m("trunk_lean", TRUNK, "°", 0, 12)],
         profiles=[prof("keeper_watcher", t("Kaleciyi okuyan", "Keeper-watcher", "Torwart-Leser"),
                        t("Son adımda kaleciye bakıp karar veriyorsun.", "You decide on the last step by watching the keeper.",
                          "Du entscheidest beim letzten Schritt mit Blick auf den Torwart.")),
                   prof("pre_decided", t("Önceden karar veren", "Pre-decided", "Vorentschieden"),
                        t("Köşen baştan belli; vuruşun sert ve net.", "Your corner is set from the start; firm, clear strike.",
                          "Deine Ecke steht fest; harter, klarer Schuss.")),
                   prof("stutter", t("Duraksamalı koşu", "Stutter run", "Stotteranlauf"),
                        t("Ritim bozarak kaleciyi erken hareket ettiriyorsun.", "You break rhythm to make the keeper move early.",
                          "Du brichst den Rhythmus, damit der Torwart früh reagiert.")),
                   prof("panenka", t("Panenka ruhu", "Panenka spirit", "Panenka-Geist"),
                        t("Cesaret isteyen yumuşak vuruşlara yatkınsın.", "You lean towards daring soft chips.",
                          "Du neigst zu mutigen, weichen Lupfern."))]),
    dict(id="football.long_shot", sport="football", icon="sports_soccer", min=2, max=12,
         title=t("Uzaktan şut", "Long shot", "Fernschuss"),
         guide=[SIDE, BALL, STEADY],
         phases=phases(("approach", .2), ("plant", .25), ("contact", .35), ("follow", .2)),
         metrics=[m("plant_knee", KNEE, "°", 130, 155), m("trunk_lean", TRUNK, "°", 5, 18)],
         profiles=[prof("power", t("Füze", "Rocket", "Rakete"), t("Gücün bilekten geliyor.", "Your power comes from the ankle lock.", "Deine Kraft kommt aus dem festen Sprunggelenk.")),
                   prof("dipper", t("Düşen top", "Dipper", "Senkschuss"), t("Topun üst yarısına vurup düşürüyorsun.", "You hit the top half so the ball dips.", "Du triffst die obere Hälfte, der Ball senkt sich.")),
                   prof("curler", t("Kıvrık şut", "Curler", "Bogenschuss"), t("İç üstle uzak köşeye kıvırıyorsun.", "You curl it to the far post with the instep.", "Du drehst ihn mit dem Innenrist ins lange Eck.")),
                   prof("volley", t("Voleci", "Volleyer", "Volleyschütze"), t("Topu yere düşürmeden vurmayı seviyorsun.", "You like to strike it before it lands.", "Du nimmst den Ball gern direkt."))]),
    dict(id="football.header", sport="football", icon="sports_soccer", min=2, max=10,
         title=t("Kafa vuruşu", "Header", "Kopfball"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("jump", .3), ("head", .25), ("contact", .3), ("landing", .15)),
         metrics=[m("jump_height", JUMP_H, "cm", 30, 60), m("trunk_lean", TRUNK, "°", 10, 30)],
         profiles=[prof("attacker", t("Hava hakimi", "Aerial threat", "Kopfballungeheuer"), t("Zamanlaman güçlü, en yüksek noktada vuruyorsun.", "Great timing — you hit it at the peak.", "Starkes Timing — du triffst am höchsten Punkt.")),
                   prof("glancer", t("Sıyırıcı", "Glancer", "Verlängerer"), t("Topa yön vererek köşeye sıyırıyorsun.", "You redirect the ball with a glance.", "Du verlängerst den Ball mit Gefühl.")),
                   prof("power", t("Gövde vuruşu", "Power header", "Wuchtkopfball"), t("Gövdeni yay gibi kullanıyorsun.", "You use your trunk like a bow.", "Du nutzt den Oberkörper wie einen Bogen.")),
                   prof("defender", t("Savunmacı uzaklaştırma", "Defensive clearance", "Abwehrkopfball"), t("Yükseklik ve mesafe öncelikli.", "Height and distance first.", "Höhe und Weite zuerst."))]),
    dict(id="football.cross", sport="football", icon="sports_soccer", min=2, max=12,
         title=t("Orta", "Cross", "Flanke"),
         guide=[SIDE, BALL, STEADY],
         phases=phases(("approach", .2), ("plant", .25), ("contact", .35), ("follow", .2)),
         metrics=[m("plant_knee", KNEE, "°", 135, 160), m("trunk_lean", TRUNK, "°", 0, 15)],
         profiles=[prof("whipped", t("Kesik orta", "Whipped cross", "Scharfe Flanke"), t("Kaleciyle defans arasına sert ve kıvrık.", "Hard and curling between keeper and defence.", "Scharf und gedreht zwischen Torwart und Abwehr.")),
                   prof("floated", t("Asma orta", "Floated cross", "Hohe Flanke"), t("Yüksek, uzun direğe.", "High, to the far post.", "Hoch, an den langen Pfosten.")),
                   prof("driven", t("Yerden orta", "Driven low", "Flache Hereingabe"), t("Altı pasa yerden ve hızlı.", "Low and fast across the six-yard box.", "Flach und schnell durch den Fünfer.")),
                   prof("early", t("Erken orta", "Early cross", "Frühe Flanke"), t("Rakip yerleşmeden gönderiyorsun.", "You deliver before the defence sets.", "Du flankst, bevor die Abwehr steht."))]),
    # 🏀 Basketball
    dict(id="basketball.free_throw", sport="basketball", icon="sports_basketball", min=2, max=10,
         title=t("Serbest atış", "Free throw", "Freiwurf"),
         guide=[t("Atış elinin tarafından, yandan çek; pota da kadrajda olsun.", "Film from your shooting-hand side; keep the rim in frame.",
                  "Von der Wurfhand-Seite filmen; Korb im Bild."), STEADY, LIGHT],
         phases=phases(("stance", .2), ("load", .25), ("release", .4), ("follow", .15)),
         metrics=[m("elbow", ELBOW, "°", 80, 100), m("knee_bend", KNEE_BEND, "°", 110, 140), m("release_time", RELEASE_T, "sn", 0.4, 0.8)],
         profiles=[prof("one_motion", t("Tek hareket", "One-motion", "Ein-Bewegung"), t("Dizden bileğe kesintisiz bir akış.", "One fluid chain from knees to wrist.", "Eine fließende Kette von Knie bis Handgelenk.")),
                   prof("set_shot", t("Duraklı atış", "Two-motion set", "Zwei-Phasen-Wurf"), t("Topu alnında bekletip bırakıyorsun.", "You pause the ball at your forehead, then release.", "Du hältst den Ball an der Stirn, dann Abwurf.")),
                   prof("high_arc", t("Yüksek kavis", "High arc", "Hoher Bogen"), t("Topu yüksek gönderiyorsun; çember daha geniş görünür.", "You shoot high — the rim plays bigger.", "Du wirfst hoch — der Ring wirkt größer.")),
                   prof("flat", t("Düz atış", "Flat shot", "Flacher Wurf"), t("Kavis düşük; isabet için hata payın dar.", "Low arc — a small margin for error.", "Flacher Bogen — wenig Fehlertoleranz."))]),
    dict(id="basketball.jump_shot", sport="basketball", icon="sports_basketball", min=2, max=10,
         title=t("Üçlük / sıçrayarak atış", "Jump shot", "Sprungwurf"),
         guide=[t("Yandan çek, potayı ve tüm vücudunu kadrajda tut.", "Film from the side with the rim and your whole body in view.",
                  "Seitlich filmen, Korb und ganzer Körper im Bild."), STEADY, LIGHT],
         phases=phases(("load", .2), ("jump", .25), ("release", .4), ("landing", .15)),
         metrics=[m("elbow", ELBOW, "°", 80, 100), m("jump_height", JUMP_H, "cm", 15, 45), m("release_time", RELEASE_T, "sn", 0.35, 0.7)],
         profiles=[prof("quick", t("Hızlı bırakış", "Quick release", "Schneller Abwurf"), t("Topu tepe noktasından önce bırakıyorsun.", "You release before the peak.", "Du wirfst vor dem höchsten Punkt ab.")),
                   prof("high_release", t("Tepede bırakış", "Peak release", "Abwurf am Scheitel"), t("Sıçrayışın tepesinde, savunmanın üstünden.", "At the top of the jump, over the defence.", "Am Scheitelpunkt, über der Verteidigung.")),
                   prof("step_back", t("Geri adım", "Step-back", "Step-back"), t("Alan yaratıp atıyorsun.", "You create space, then shoot.", "Du schaffst Raum, dann Wurf.")),
                   prof("catch_shoot", t("Al-at", "Catch & shoot", "Catch & Shoot"), t("Topu alır almaz atıyorsun.", "You shoot straight off the catch.", "Du wirfst direkt nach dem Fangen."))]),
    dict(id="basketball.layup", sport="basketball", icon="sports_basketball", min=2, max=10,
         title=t("Turnike", "Layup", "Korbleger"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("approach", .25), ("jump", .3), ("release", .3), ("landing", .15)),
         metrics=[m("approach_steps", STEPS, "", 2, 2), m("jump_height", JUMP_H, "cm", 25, 60)],
         profiles=[prof("classic", t("Klasik", "Classic", "Klassisch"), t("İki adım, panya kullanımı.", "Two steps, use of the glass.", "Zwei Schritte, Brett benutzt.")),
                   prof("finger_roll", t("Parmak ucu", "Finger roll", "Finger Roll"), t("Topu yumuşakça yuvarlıyorsun.", "You roll it softly off the fingertips.", "Du rollst ihn sanft ab.")),
                   prof("euro", t("Euro step", "Euro step", "Euro-Step"), t("Yön değiştirerek savunmayı atlatıyorsun.", "You change direction to beat the defender.", "Du wechselst die Richtung am Verteidiger vorbei.")),
                   prof("power", t("Güçlü bitiriş", "Power finish", "Kraftvoller Abschluss"), t("Temasa rağmen çembere gidiyorsun.", "You finish through contact.", "Du schließt trotz Kontakt ab."))]),
    dict(id="basketball.rebound", sport="basketball", icon="sports_basketball", min=2, max=10,
         title=t("Ribaund sıçrayışı", "Rebound jump", "Rebound-Sprung"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("stance", .25), ("jump", .35), ("contact", .25), ("landing", .15)),
         metrics=[m("knee_bend", KNEE_BEND, "°", 90, 120), m("jump_height", JUMP_H, "cm", 30, 70)],
         profiles=[prof("box_out", t("Perdeleyici", "Box-out", "Ausboxer"), t("Önce pozisyon, sonra sıçrayış.", "Position first, then jump.", "Erst Position, dann Sprung.")),
                   prof("explosive", t("Patlayıcı", "Explosive", "Explosiv"), t("Yerden çabuk kopuyorsun.", "You leave the floor fast.", "Du hebst schnell ab.")),
                   prof("tip", t("Dokundurucu", "Tipper", "Tipper"), t("Topu havada yönlendiriyorsun.", "You tip it in the air.", "Du tippst ihn in der Luft.")),
                   prof("two_hands", t("İki el sağlam", "Two-hand secure", "Beidhändig sicher"), t("Topu iki elle güvenceye alıyorsun.", "You secure it with both hands.", "Du sicherst ihn mit beiden Händen."))]),
    # 🎾 Tennis
    dict(id="tennis.serve", sport="tennis", icon="sports_tennis", min=2, max=10,
         title=t("Servis", "Serve", "Aufschlag"),
         guide=[t("Yandan, file tarafına dönük çek; raket ve top atışı kadrajda olsun.", "Film side-on; keep racket and toss in frame.",
                  "Seitlich filmen; Schläger und Ballwurf im Bild."), STEADY, LIGHT],
         phases=phases(("toss", .25), ("trophy", .25), ("contact", .35), ("follow", .15)),
         metrics=[m("knee_bend", KNEE_BEND, "°", 110, 140), m("contact_height", CONTACT_H, "%", 140, 160), m("trunk_lean", TRUNK, "°", 10, 25)],
         profiles=[prof("flat", t("Düz bombacı", "Flat bomber", "Flacher Kanonier"), t("Hız öncelikli, düz temas.", "Pace first, flat contact.", "Tempo zuerst, flacher Treffpunkt.")),
                   prof("kick", t("Kick servisçi", "Kick server", "Kick-Aufschläger"), t("Topa üstten dönme veriyorsun; yüksek sekiyor.", "Heavy topspin — it kicks up high.", "Viel Topspin — er springt hoch ab.")),
                   prof("slice", t("Slice ustası", "Slicer", "Slice-Spieler"), t("Top yana kaçıyor, rakibi dışarı çekiyor.", "It swings wide and pulls the opponent out.", "Er dreht weg und zieht den Gegner raus.")),
                   prof("placer", t("Yerleştirici", "Placer", "Platzierer"), t("Hız değil isabet; T noktası ve köşeler.", "Accuracy over speed — the T and the corners.", "Präzision statt Tempo — T und Ecken."))]),
    dict(id="tennis.forehand", sport="tennis", icon="sports_tennis", min=2, max=10,
         title=t("Forehand", "Forehand", "Vorhand"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("prep", .25), ("swing", .25), ("contact", .35), ("follow", .15)),
         metrics=[m("knee_bend", KNEE_BEND, "°", 120, 150), m("elbow", ELBOW, "°", 100, 160)],
         profiles=[prof("topspin", t("Topspin makinesi", "Topspin machine", "Topspin-Maschine"), t("Aşağıdan yukarı, ağır top.", "Low to high, heavy ball.", "Von unten nach oben, schwerer Ball.")),
                   prof("flat", t("Düz vurucu", "Flat hitter", "Flachspieler"), t("Topu erken ve düz alıyorsun.", "You take it early and flat.", "Du nimmst ihn früh und flach.")),
                   prof("inside_out", t("Ters forehand", "Inside-out", "Inside-out"), t("Backhand köşesinden dönüp vuruyorsun.", "You run around the backhand.", "Du umläufst die Rückhand.")),
                   prof("counter", t("Karşı vurucu", "Counter-puncher", "Konterspieler"), t("Rakibin gücünü kullanıyorsun.", "You use the opponent's pace.", "Du nutzt das Tempo des Gegners."))]),
    dict(id="tennis.backhand", sport="tennis", icon="sports_tennis", min=2, max=10,
         title=t("Backhand", "Backhand", "Rückhand"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("prep", .25), ("swing", .25), ("contact", .35), ("follow", .15)),
         metrics=[m("knee_bend", KNEE_BEND, "°", 120, 150), m("trunk_lean", TRUNK, "°", 0, 15)],
         profiles=[prof("one_hand", t("Tek el sanatçı", "One-hander", "Einhänder"), t("Geniş açı ve slice seçenekleri.", "Wide angles and slice options.", "Weite Winkel und Slice-Optionen.")),
                   prof("two_hand", t("Çift el duvar", "Two-hand wall", "Beidhändige Wand"), t("Sağlam ve istikrarlı.", "Solid and consistent.", "Solide und konstant.")),
                   prof("slice", t("Slice'çı", "Slicer", "Slice-Spieler"), t("Alçak ve kayan toplar.", "Low, skidding balls.", "Flache, rutschende Bälle.")),
                   prof("line", t("Çizgi avcısı", "Line hunter", "Linienjäger"), t("Paralele cesur vuruşlar.", "Brave shots down the line.", "Mutige Schläge die Linie entlang."))]),
    # 🏐 Volleyball
    dict(id="volleyball.serve", sport="volleyball", icon="sports_volleyball", min=2, max=10,
         title=t("Servis", "Serve", "Aufschlag"),
         guide=[t("Yandan çek; top atışı ve vuruş kolu kadrajda olsun.", "Film from the side; keep the toss and hitting arm in frame.",
                  "Seitlich filmen; Ballwurf und Schlagarm im Bild."), STEADY, LIGHT],
         phases=phases(("toss", .25), ("approach", .2), ("contact", .4), ("follow", .15)),
         metrics=[m("elbow", ELBOW, "°", 150, 180), m("contact_height", CONTACT_H, "%", 130, 150)],
         profiles=[prof("float", t("Float", "Float", "Flatteraufschlag"), t("Dönmeyen, havada sallanan top.", "Spinless ball that wobbles in the air.", "Drallfreier, flatternder Ball.")),
                   prof("jump_spin", t("Smaç servis", "Jump spin", "Sprungaufschlag"), t("Sıçrayıp üstten dönme veriyorsun.", "You jump and add heavy topspin.", "Sprung mit viel Topspin.")),
                   prof("jump_float", t("Sıçramalı float", "Jump float", "Sprung-Flatter"), t("Sıçrayış + dönmeyen top.", "Jump plus a spinless ball.", "Sprung plus drallfreier Ball.")),
                   prof("tactical", t("Taktik servisçi", "Tactical server", "Taktischer Aufschläger"), t("Boşluğa ve zayıf alıcıya.", "Into the seams and the weak receiver.", "In die Lücken, auf den schwachen Annahmespieler."))]),
    dict(id="volleyball.spike", sport="volleyball", icon="sports_volleyball", min=2, max=10,
         title=t("Smaç", "Spike", "Angriffsschlag"),
         guide=[t("Yandan, file hizasından çek; yaklaşma ve sıçrayış tam görünsün.", "Film side-on from the net line; approach and jump fully visible.",
                  "Seitlich auf Netzhöhe filmen; Anlauf und Sprung ganz sichtbar."), STEADY, LIGHT],
         phases=phases(("approach", .25), ("jump", .25), ("contact", .35), ("landing", .15)),
         metrics=[m("approach_steps", STEPS, "", 3, 4), m("jump_height", JUMP_H, "cm", 40, 80), m("elbow", ELBOW, "°", 150, 180)],
         profiles=[prof("power", t("Çekiç", "Hammer", "Hammer"), t("Tam kol, en yüksek noktada sert vuruş.", "Full arm swing, hard at the peak.", "Voller Armzug, hart am Scheitel.")),
                   prof("tooler", t("Bloğu kullanan", "Tooler", "Block-Ausnutzer"), t("Topu bloğa çarptırıp dışarı atıyorsun.", "You wipe it off the block.", "Du schlägst den Block an.")),
                   prof("angle", t("Açı ustası", "Angle hitter", "Winkelspieler"), t("Çapraza keskin açılar.", "Sharp cross-court angles.", "Scharfe Diagonalwinkel.")),
                   prof("quick", t("Hızlı hücumcu", "Quick attacker", "Schnellangreifer"), t("Pasörle kısa ritim.", "Short tempo with the setter.", "Kurzes Tempo mit dem Zuspieler."))]),
    dict(id="volleyball.dig", sport="volleyball", icon="sports_volleyball", min=2, max=10,
         title=t("Manşet", "Dig / pass", "Baggern"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("stance", .3), ("platform", .35), ("contact", .25), ("follow", .1)),
         metrics=[m("knee_bend", KNEE_BEND, "°", 90, 130), m("trunk_lean", TRUNK, "°", 20, 40)],
         profiles=[prof("rock", t("Kaya", "Rock", "Fels"), t("Platformun sabit, top hep aynı yere.", "Stable platform, ball to the same spot.", "Stabile Plattform, Ball immer gleich.")),
                   prof("digger", t("Plonjoncu", "Floor digger", "Abwehrkünstler"), t("Zor topları yerden çıkarıyorsun.", "You save the hard ones off the floor.", "Du holst die schweren Bälle vom Boden.")),
                   prof("soft", t("Yumuşak eller", "Soft hands", "Weiche Hände"), t("Topun hızını iyi emiyorsun.", "You absorb pace well.", "Du nimmst Tempo gut raus.")),
                   prof("reader", t("Okuyucu", "Reader", "Leser"), t("Erken pozisyon alıyorsun.", "You get to position early.", "Du bist früh in Position."))]),
    dict(id="volleyball.set", sport="volleyball", icon="sports_volleyball", min=2, max=10,
         title=t("Parmak pas", "Set", "Pritschen"),
         guide=[SIDE, STEADY, LIGHT],
         phases=phases(("stance", .25), ("prep", .25), ("release", .35), ("follow", .15)),
         metrics=[m("elbow", ELBOW, "°", 90, 120), m("knee_bend", KNEE_BEND, "°", 120, 150)],
         profiles=[prof("high", t("Yüksek pas", "High ball", "Hohes Zuspiel"), t("Smaççıya zaman tanıyorsun.", "You give the hitter time.", "Du gibst dem Angreifer Zeit.")),
                   prof("tempo", t("Tempo pası", "Tempo set", "Tempozuspiel"), t("Hızlı ve alçak.", "Fast and low.", "Schnell und flach.")),
                   prof("back", t("Arka pas", "Back set", "Rückwärtszuspiel"), t("Gövdeyi çevirmeden arkaya.", "Backwards without turning the body.", "Nach hinten ohne Körperdrehung.")),
                   prof("jump", t("Sıçramalı pas", "Jump set", "Sprungzuspiel"), t("Havada pas, bloğu yanıltır.", "Set in the air to fool the block.", "Zuspiel im Sprung, täuscht den Block."))]),
]

# Card photo per move (ImageCredits id; chosen by eye with tool/ui_photos.py).
IMAGES = {
    "football.free_kick": "move-free-kick", "football.penalty": "move-penalty",
    "football.long_shot": "move-long-shot", "football.header": "move-header", "football.cross": "move-cross",
    "basketball.free_throw": "move-free-throw", "basketball.jump_shot": "move-jump-shot",
    "basketball.layup": "move-layup", "basketball.rebound": "move-rebound",
    "tennis.serve": "move-tennis-serve", "tennis.forehand": "move-forehand", "tennis.backhand": "move-backhand",
    "volleyball.serve": "move-volley-serve", "volleyball.spike": "move-spike",
    "volleyball.dig": "move-dig", "volleyball.set": "move-set",
}

# Where the subject sits in the photo (Flutter Alignment x, y in -1..1) so the card crop keeps it.
FOCUS: dict[str, list[float]] = {
    "basketball.free_throw": [-0.75, 0.0],  # shooter stands at the left of the frame
    # Portrait photos on the full-width last tile of their sport: keep the head in the wide crop.
    "football.cross": [0.1, -1.0],
    "tennis.backhand": [0.0, -0.92],
}

if __name__ == "__main__":
    for s in SKILLS:
        s["image"] = IMAGES[s["id"]]
        if s["id"] in FOCUS:
            s["image_focus"] = FOCUS[s["id"]]
        assert abs(sum(p["weight"] for p in s["phases"]) - 1) < 1e-9, s["id"]
    OUT.write_text(json.dumps(SKILLS, ensure_ascii=False, indent=1) + "\n")
    (OUT.parent.parent.parent / "server" / "analysis_skills.json").write_text(json.dumps(SKILLS, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(SKILLS)} skills → {OUT.relative_to(OUT.parent.parent.parent)}")
