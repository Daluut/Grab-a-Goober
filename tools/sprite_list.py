"""THE SPRITE LIST: what every fighter still needs drawn, counted from the art folders themselves.

  python3 tools/sprite_list.py   ->  docs/SPRITE_LIST.md             the whole list, KAGE first
                                     docs/sprites/<name>.md          one ready-to-paste art prompt per missing strip

A strip counts as drawn when assets/fighters/<name>/<name>_<anim>.png exists, or the older
assets/duels/source/v2/NN_<name>/<Anim>.png it stands for (duel_fighters_v2.BRIEF).
"""
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import duel_fighters_v2 as V  # noqa: E402

ORDER = ["kage", "kodi", "volt", "ganto", "odo", "brakka", "seiryu", "marlo", "nyx", "rime", "sumi", "tink", "aurel", "pip", "grimhold", "tesshin", "vesper"]

# light 1 / 2 / 3, heavy, grab catch, grab throw, ability 1, ability 2, ultimate: in each fighter's own style
STYLE = {
    "kage": ("a short right-blade cut across", "a left-blade cut back the other way", "both blades crossing in an X", "a deep crouch into a wide double X-slash", "slips in and hooks the victim's collar", "swaps to the far side and slashes them away", "sinks into his own shadow, gone, then rises blades out", "leaps spinning with both blades rising", "vanishes into darkness, a storm of blade lines, lands sheathing"),
    "kodi": ("a right claw swipe", "a left claw swipe back", "both claws raking down", "rears up like a bear and mauls downward with both arms", "bear-hugs the victim", "lifts them overhead and slams them down", "charges low, claws ripping forward three times", "plants his feet, throws his head back and roars", "calls the winter bear: rears, claws in a flurry, one last huge maul"),
    "volt": ("a straight left jab", "a right jab from the hip", "a hooking cross with sparks", "winds the right fist far back, then an electric haymaker", "clamps a sparking hand on the victim's shoulder", "shocks them, then punches them away", "crackling dash, shoulder first, fist following", "touches the visor and fires a flat beam from it", "arms wide charging, lightning bursting out, arms drop smoking"),
    "ganto": ("a short left palm tap", "a right palm tap", "a stepping double palm", "sinks low, then thrusts both hands forward", "takes the victim's wrist calmly", "turns and pushes them off with one open palm", "three advancing palm strikes", "hands together, then rises with an uppercut palm", "prays, a blur of a hundred palms, one final push"),
    "odo": ("a staff tip poke", "a lower staff poke", "a staff swing at the waist", "a wide hooked staff sweep", "hooks the victim's neck with the staff crook", "vaults them over his shoulder behind him", "throws the staff's hook out on a vine and yanks it back", "plants the staff and swings round it, both feet first", "two swings of the staff, then it goes into the floor and a tree bursts up"),
    "brakka": ("a flat cleaver swipe", "a backhand cleaver swipe", "a shoulder shove into a chop", "raises the cleaver overhead with both hands and chops down", "grabs the victim by the front of their clothes", "hoists them overhead and slams them into the floor", "winds up and swings the cleaver right round himself", "drags the blade along the ground and rips it up", "two swings of the glowing blade, then a leap and a chop as a giant cleaver falls"),
    "seiryu": ("a scroll flick like a whip", "a second flick from below", "both scroll ends snapping out", "swings a huge seal down and stamps it", "wraps the scroll round the victim", "yanks and unspools them away", "draws a glowing seal in the air and pushes it forward", "folds into paper, reappears above and strikes down", "a silver ring of scrolls spins round him, then bursts"),
    "marlo": ("a quick left jab", "a quick right jab", "a hopping knee", "swings his lantern on its chain in a big arc", "grabs the victim's sleeve", "rolls back and kicks them over himself", "lobs a lantern underhand", "runs in with alternating punches", "snuffs the light, eyes in the dark, lanterns burst at once"),
    "nyx": ("a glove zap at arm's length", "a zap with the other glove", "both gloves clapping a spark", "charges both gloves, then a short blast", "zaps a hand onto the victim's chest", "a static pulse throws them off", "points two fingers and fires a pulse", "blinks up and back leaving a static mine", "gloves overload, looping copies of the same punch, one final blast"),
    "rime": ("an ice-blade cut", "a return cut", "a turning cut", "steps back, then a long frozen lunge", "lays a frosted hand on the victim", "ice closes over them; a tap shatters it", "sweeps a hand low, a wave of ice runs along the floor", "raises both hands, a wall of ice stands up", "breathes out, everything whitens, one slow cut"),
    "sumi": ("a stepping palm", "an elbow", "a turn into a long kick", "a hand on the floor, the leg straight up, and an axe kick down", "takes the victim's wrist", "turns them round her and drops them", "points up, then pulls down: a giant porcelain hand squashes them flat", "sends the doll in front of her: a blast from its clockwork heart", "the doll grows as big as she is: a palm, a kick and an axe kick from both sides at once, then it is small again"),
    "tink": ("a gauntlet jab", "a jab with the other gauntlet", "a gauntlet hook", "pulls the piston back, steam, then a huge punch", "clamps the gauntlet on the victim", "the piston fires and launches them", "winds the piston up and holds it, then fires", "the gauntlets shoot off his arms like rockets, one after the other", "scrap locks onto his arm as one giant gauntlet: a swing across, then a smash from above"),
    "aurel": ("a quick sword cut", "a backhand cut", "a wide cut with a step", "drops low, then a rising sword cut", "takes the victim by the collar", "turns under one wing and throws them aside", "beats his wings, rises, then dives in sword first", "wings close round him like a shield, then burst open, and a cut", "two cuts on the wing, then a dive that drives the sword into the floor as the sun comes up behind it"),
    "pip": ("swats with the book", "swats back with the book", "slams the book shut on the victim", "flings the ink pot in a wide splash", "tugs the victim by the belt", "trips them over a stack of pages", "shakes the pen: a blot flies out and lands", "runs through the page, coming out the other side", "writes furiously in the air, the page fills, a full stop"),
    "grimhold": ("a short hammer bump", "a bump with the haft", "a shoulder into a hammer swing", "heaves the hammer overhead and drops it", "grabs with one huge hand", "swings the victim round and drops them like iron", "stands behind the planted hammer, takes a blow and swings it back", "rams them along with the hammer held level, then heaves them up", "two swings of the glowing hammer, a temple gate slams shut on them, he leaps and breaks it"),
    "tesshin": ("a quick cut", "a cut back", "a two-handed cut", "a rising cut", "catches the victim's arm", "steps behind and cuts them loose", "runs through them with a light cut, then sheathes: the real one opens on the click", "throws a red thread that ties them, then plucks it", "three red cuts, turns his back, sheathes, and the last cut opens on the click"),
    "vesper": ("a short knife stab", "a stab with the other hand", "a spinning double stab", "throws a pair of knives at arm's length", "catches the victim's sleeve with a knife", "spins them round and kicks them off", "fans three knives forward", "backflips and throws a knife on the way", "tips her hat, a rain of knives, catches the last one"),
}

# name: (frames, tier, victim sprite needed, effect sheet, used for, poses). {n} = a STYLE entry
R = {
    "idle": (6, 1, "-", "-", "standing", "1 neutral guard; 2 chest rises; 3 top of breath, hair up a pixel; 4 hold; 5 chest falls; 6 low point, cloth settles"),
    "walk": (8, 1, "-", "-", "walking (played backwards when backing off)", "1 right heel plants ahead; 2 weight on it, body lowest; 3 left leg passes; 4 body highest, left knee up; 5 left heel plants; 6 weight, lowest; 7 right leg passes; 8 highest. The planted foot moves back the same number of pixels every frame"),
    "run": (8, 1, "-", "-", "running (double-tap)", "as walk with a deep forward lean, both feet off the floor on frames 4 and 8, cloth streaming back"),
    "turn": (2, 1, "-", "-", "turning round", "1 body side-on, weight back; 2 facing the viewer, feet crossing"),
    "jump_start": (2, 1, "-", "-", "jump wind-up", "1 deep knee bend, arms back; 2 toes pushing off, arms swinging up"),
    "rise": (3, 1, "-", "-", "going up", "1 stretched long, arms up; 2 knees tucking, cloth down; 3 tucked"),
    "apex": (2, 1, "-", "-", "top of the jump", "1 knees tucked, cloth floating; 2 same, hair a pixel higher"),
    "fall": (2, 1, "-", "-", "coming down (loops)", "1 legs reaching down, cloth up; 2 same, cloth fluttering"),
    "land": (3, 1, "-", "dust", "landing", "1 squashed low, knees wide; 2 half up; 3 nearly in guard"),
    "crouch_down": (2, 1, "-", "-", "going into a crouch", "1 half down; 2 fully down"),
    "crouch_idle": (4, 1, "-", "-", "crouching (loops)", "1 low guard, about 72 px tall; 2 breath up; 3 hold; 4 breath down"),
    "block": (3, 1, "-", "-", "standing guard", "1 guard coming up; 2 guard firm, weight back; 3 guard pushed back half a step"),
    "crouch_block": (2, 1, "-", "-", "low guard", "1 crouched, guard across the shins; 2 same, pushed"),
    "hurt_high": (3, 1, "-", "-", "hit high or mid", "1 head snapped back; 2 body bent back, one foot up; 3 recovering"),
    "hurt_low": (3, 1, "-", "-", "hit in the legs or crouching", "1 folded over the belly; 2 knee buckling; 3 recovering"),
    "knockdown": (5, 1, "-", "dust", "falling to the floor (KO, throws, sweeps)", "1 thrown back, feet leaving the floor; 2 flat in the air; 3 shoulders hit the floor; 4 small bounce; 5 lying flat, held"),
    "getup": (4, 1, "-", "-", "getting up", "1 rolling onto a hand; 2 on one knee; 3 rising; 4 back in guard"),
    "light_1": (4, 1, "-", "slash or impact", "LIGHT 1", "1 small wind-up; 2 smear; 3 IMPACT: {0}, arm fully out; 4 pulling back"),
    "light_2": (4, 1, "-", "slash or impact", "LIGHT 2", "1 weight changes side; 2 smear; 3 IMPACT: {1}; 4 pulling back"),
    "light_3": (6, 1, "-", "slash or impact", "LIGHT 3, the finisher", "1 steps in; 2 big wind-up; 3 smear; 4 IMPACT: {2}, exaggerated; 5 follow-through past the target; 6 recovering"),
    "heavy": (8, 1, "-", "slash or impact", "HEAVY", "1 to 3 wind-up: {3}; 4 smear; 5 IMPACT, the biggest pose of the set, held; 6 follow-through; 7 off balance; 8 back in guard"),
    "grab_start": (4, 1, "-", "-", "GRAB: reaching", "1 arm drawn back, hand open; 2 lunging, both feet down; 3 arm fully out, hand open; 4 hand closing"),
    "grab_miss": (4, 1, "-", "-", "GRAB: missed (long and open)", "1 hand closes on air; 2 stumbles forward; 3 off balance, arm down; 4 gathering himself"),
    "grab_connect": (3, 1, "the victim plays grabbed", "flash", "GRAB: caught (the freeze)", "1 {4}; 2 pulls them close; 3 set, ready to throw. Draw ONLY this fighter: the game puts the victim in their hands"),
    "grab_throw": (8, 1, "the victim plays grabbed, then thrown", "impact", "GRAB: the throw", "1 to 4: {5}; 5 IMPACT, the moment of letting go; 6 follow-through; 7 settling; 8 back in guard. Only this fighter"),
    "grabbed": (3, 1, "this IS the victim sprite", "-", "being held by anyone", "1 caught, eyes wide; 2 pulled forward on tiptoe, arms loose; 3 struggling. Generic: every fighter's grab uses it"),
    "thrown": (5, 1, "this IS the victim sprite", "-", "being thrown by anyone", "1 lifted, bent backwards; 2 upside down; 3 stretched out flying; 4 turning over; 5 about to land on the back"),
    "run_stop": (2, 2, "-", "dust", "skidding to a stop", "1 heels dug in, leaning back; 2 half back to guard"),
    "dash": (4, 2, "-", "trail", "DASH (forward; a separate drawn dash_back exists)", "1 low push-off; 2 stretched flat; 3 same, trailing foot off the floor; 4 braking"),
    "hurt_air": (4, 2, "-", "-", "hit in the air", "1 bent in half; 2 spinning; 3 upside down; 4 dropping back first"),
    "knockback": (4, 2, "-", "-", "a heavy hit", "1 lifted off the heels; 2 flung back, arms ahead; 3 sliding on one foot; 4 catching balance"),
    "launcher": (7, 2, "-", "slash up", "W + HEAVY", "1, 2 dropping low; 3 smear upward; 4 IMPACT: strike at full reach straight up; 5 up on the toes; 6 dropping back; 7 guard"),
    "low": (5, 2, "-", "impact", "S + LIGHT", "1 down in a crouch; 2 smear; 3 IMPACT: a poke at the shins; 4 pulling back; 5 low guard"),
    "sweep": (7, 2, "-", "slash low", "S + HEAVY", "1, 2 spinning down low; 3 smear along the floor; 4 IMPACT: leg or weapon fully out at ankle height; 5 through; 6 rising; 7 guard"),
    "air_light": (5, 2, "-", "slash", "LIGHT in the air", "1 tucked; 2 smear; 3 IMPACT: {0}, aimed down and forward; 4 back in; 5 falling pose"),
    "air_heavy": (6, 2, "-", "slash down", "HEAVY in the air", "1 arched back, weapon overhead; 2 top; 3 smear; 4 IMPACT: driven straight down; 5 body follows; 6 falling pose"),
    "dash_attack": (6, 2, "-", "trail", "DASH + LIGHT", "1 low sprint; 2 shoulder drops; 3 IMPACT: full-stretch strike on the move; 4 held, sliding; 5 braking; 6 guard"),
    "ability_1": (8, 2, "-", "yes, its own", "ability 1", "1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: {6}"),
    "ability_2": (8, 2, "-", "yes, its own", "ability 2", "1 to 3 wind-up; 4 IMPACT; 5, 6 follow-through; 7, 8 recovering. The move: {7}"),
    "ult_start": (6, 2, "-", "yes, its own", "ultimate: start", "power gathering, ending in the pose just before: {8}"),
    "ult_loop": (8, 2, "-", "yes, its own", "ultimate: the hits (loops)", "the middle of: {8}"),
    "ult_end": (6, 2, "-", "yes, its own", "ultimate: last blow and hold", "the last moment of: {8}. Frame 2 is the impact"),
    "intro": (8, 2, "-", "-", "before round 1", "arrives in character, ends in the first idle frame"),
    "taunt": (6, 2, "-", "-", "taunt", "a short teasing gesture in character"),
    "victory": (8, 2, "-", "-", "winning", "a celebration in character, the last frame held"),
    "defeat": (5, 2, "-", "-", "losing", "drops to the knees, then down; last frame held"),
    "timeover": (4, 2, "-", "-", "losing on time", "looks up at the clock, shoulders drop"),
}
STILLS = {"portrait_full": "256 x 256", "portrait_hurt": "256 x 256", "bust_ult": "256 x 256", "eyes_closeup": "256 x 64", "name_card": "320 x 64"}
# everything that is not a fighter strip: art | size | where it goes | how it is now
OTHER = """
## OTHER ART

| Art | Size | File | Used for | Now |
|---|---|---|---|---|
| Rank emblems, 9 | 64 x 64 each | `assets/ui/rank_emblems.png` | ranks everywhere | drawn; upload it for sharper loading (the game draws the same pixels itself until then) |
| Shop pictures, 21 | 40 x 40 each | `assets/ui/shop_art.png` | the ROBUX tab | drawn (`tools/shop_art.py`); upload is optional, the game draws the same pixels itself. `assets/ui/products/` has each one at 512 x 512 for the Creator Hub |
| Ability effect sheets, 34 | 64 x 64 to 192 x 128 a frame, 6 to 8 frames | `assets/effects/<fighter>_ability_1.png`, `_2.png` | Q and E of each fighter | none painted: drawn in code from pixel shapes, each fighter's own |
| Ultimate effect sheets, 17 | up to 384 x 216 a frame, 8 frames | `assets/effects/<fighter>_ult.png` | the final blow | none painted: drawn in code |
| UI kit, 9-slice: buttons in 5 states, 2 panels, tab, keycap | 48 x 24 and 48 x 48 | `assets/ui/kit.png` | every screen | not needed: the whole look is drawn in code (`duels/client/Theme.lua`); painted pieces would only add texture |
| UI icons, 24 | 16 x 16 | `assets/ui/icons.png` | buttons, missions, rewards | drawn in code |
| Battle pass skins, 4 | a full fighter sheet each | `assets/duels/v2/skins/SkinS1Kage_1.png`, `SkinS1Tesshin_1.png`, `SkinS1Aurel_1.png`, `SkinS1Pip_1.png` | season 1 | recoloured copies of the fighters: made, NOT uploaded. A new outfit needs every strip drawn again |
| Faces for those 4 skins | 64 x 64, 4 faces each | a new row in `assets/duels/portraits_skins.png` | select, HUD, results | none: the fighter's normal face shows |
| Battle pass plates, frames, trails, K.O., victory and ultimate looks, 17 | - | - | season 1 | drawn in code: nothing to paint |
| Signature skins, 17 | 16 strips, 61 frames each can be drawn now (1,037 frames), the rest after the fighter's own | `assets/fighters/<name>/skins/<slug>/` | shop, battle pass | none: designed only, not shown or sold. Prompts: `docs/skins/` |
| Season banner art | 640 x 360 | `assets/ui/season_1.png` | battle pass header | none: a stage picture stands in |
"""
PROMPT = (
    "Pixel art sprite strip of this exact character for a 2D fighting game. Same face, outfit, colours and weapon in every "
    "frame. 128x128 px per frame, facing right, transparent background, feet on row 120, body centred on column 64, about "
    "112 px tall, 1 px dark outline, at most 32 colours, light from upper left, crisp pixels, no blur, gradients or "
    "anti-aliasing. One horizontal strip: {anim}, {n} frames. Poses: {poses}. Wind-up, one exaggerated impact pose, "
    "follow-through; hair and cloth trail the movement."
)
CALM = " Wind-up, one exaggerated impact pose, follow-through;"  # not for strips without a blow


def drawn(name):
    """-> the brief's names this fighter already has a strip for"""
    old = glob.glob(os.path.join(ROOT, "assets", "duels", "source", "v2", "*_" + name))
    have = {os.path.basename(f)[:-4] for d in old for f in glob.glob(os.path.join(d, "*.png"))}
    new = os.path.join(ROOT, "assets", "fighters", name)
    out = {a for a in R if V.BRIEF[a] in have or os.path.exists(os.path.join(new, f"{name}_{a}.png"))}
    stills = {a for a in STILLS if os.path.exists(os.path.join(new, f"{name}_{a}.png"))}
    return out, stills


def poses(name, anim):
    return R[anim][5].format(*STYLE[name])


def main():
    os.makedirs(os.path.join(ROOT, "docs", "sprites"), exist_ok=True)
    assert set(R) <= set(V.BRIEF), "an animation the pipeline does not know"
    rows, body = [], []
    for name in ORDER:
        have, stills = drawn(name)
        need = [a for a in R if a not in have]
        first = [a for a in need if R[a][1] == 1]
        count, count1 = sum(R[a][0] for a in need), sum(R[a][0] for a in first)
        rows.append(f"| {name.upper()} | {len(have)} of {len(R)} | {len(first)} strips, {count1} frames | {len(need) - len(first)} strips, {count - count1} frames | {count} | {len(STILLS) - len(stills)} |")
        out = [f"# {name.upper()}: strips to draw\n", "Made by `tools/sprite_list.py`. Attach the fighter's idle strip to every prompt, so the character stays the same.",
               f"Save each one as `assets/fighters/{name}/{name}_<animation>.png` (one horizontal strip), then run `python3 tools/duel_fighters_v2.py`.\n"]
        for tier, title in ((1, "Essentials first"), (2, "Later")):
            out.append(f"## {title}\n")
            for a in [x for x in need if R[x][1] == tier]:
                n, _, victim, fx, use, _ = R[a]
                p = PROMPT.format(anim=a, n=n, poses=poses(name, a))
                if "IMPACT" not in p and "impact pose" in p and a not in ("ability_1", "ability_2", "ult_start", "ult_loop", "ult_end"):
                    p = p.replace(CALM, "").replace(" hair and cloth trail", " Hair and cloth trail")
                out += [f"### {name}_{a}.png\n", f"{n} frames, {n * 128} x 128. Used for: {use}. Victim sprite: {victim}. Effect sheet: {fx}.\n", "```text", p, "```\n"]
        out.append("## Cutscene art\n")
        out += [f"- `{name}_{a}.png`, {size}" for a, size in STILLS.items() if a not in stills]
        open(os.path.join(ROOT, "docs", "sprites", name + ".md"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
        body.append(f"\n## {name.upper()}\n\nDrawn: {', '.join(a for a in R if a in have)}.\nPrompts: `docs/sprites/{name}.md`\n\n| Animation | Frames | Tier | Poses | File | Victim sprite | Effect sheet | Used for |\n|---|---|---|---|---|---|---|---|")
        for a in sorted(need, key=lambda x: R[x][1]):
            n, tier, victim, fx, use, _ = R[a]
            body.append(f"| {a} | {n} | {'essential' if tier == 1 else 'later'} | {poses(name, a)} | `{name}_{a}.png` ({n * 128} x 128) | {victim} | {fx} | {use} |")
    total = sum(int(r.split("|")[5]) for r in rows)
    text = f"""# SPRITE LIST

Made by `tools/sprite_list.py` from the art folders: run it again after adding strips and it updates itself.
**Missing in all: {total} frames, {total // len(ORDER)} for each fighter.** Art that is not a fighter strip is at the end (OTHER ART).
Every frame is 128 x 128, facing right, feet on row 120, body centred on column 64, about 112 px tall, at most 32 colours.
Files go in `assets/fighters/<name>/<name>_<animation>.png`, one horizontal strip each. No mirrored copies.

Until a strip is drawn the game shows the closest one the fighter has (a labelled stand-in in the Sprite Viewer, F7 in Studio).

| Fighter | Strips drawn | Essentials missing | Later missing | Frames missing | Cutscene pictures missing |
|---|---|---|---|---|---|
""" + "\n".join(rows) + "\n" + "\n".join(body) + "\n" + OTHER
    open(os.path.join(ROOT, "docs", "SPRITE_LIST.md"), "w", encoding="utf-8", newline="\n").write(text)
    print("\n".join(rows))


if __name__ == "__main__":
    main()
