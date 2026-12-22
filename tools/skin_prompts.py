"""Writes docs/skins/<fighter>.md: a ready art prompt for every strip of that fighter's signature skin (SkinDesigns.lua),
and docs/skins/README.md, the overview. Run it again after changing a design or drawing strips.
Run:  python tools/skin_prompts.py"""
import os

import duel_fighters_v2 as V
import skin_art
import sprite_list as L

ROOT = skin_art.ROOT
PROMPT = ("Pixel art sprite strip of this exact character wearing a new outfit: {look}. Keep the same face, body shape, height and "
          "proportions as the reference, and the same poses as the attached base frames. 128x128 px per frame, facing right, transparent "
          "background, feet on row 120, body centred on column 64, about 112 px tall, 1 px dark outline, at most 32 colours, crisp pixels, no "
          "blur, gradients or anti-aliasing. One horizontal strip: {anim}, {n} frames, matching the base frames pose for pose.")
STILL = ("Pixel art, {size}: this exact character wearing a new outfit: {look}. Same face as the reference, 1 px dark outline, at most 32 "
         "colours, crisp pixels, transparent background. Picture: {what}.")


def main():
    out = os.path.join(ROOT, "docs", "skins")
    os.makedirs(out, exist_ok=True)
    rows = []
    for sk in skin_art.designs():
        who = V.FOLDERS[sk["fighter"] - 1].split("_", 1)[1]
        at = skin_art.cells(sk["fighter"])
        have, _ = L.drawn(who)
        folder = f"assets/fighters/{who}/skins/{sk['slug']}"
        done = {a for a in L.R if os.path.exists(os.path.join(ROOT, folder, f"{who}_{sk['slug']}_{a}.png"))}
        ready = [a for a in L.R if a in have and V.BRIEF[a] in at and a not in done]
        n = sum(len(at[V.BRIEF[a]]) for a in ready)
        rows.append(f"| {sk['name']} | {sk['tier']} | {len(done)} | {len(ready)} strips, {n} frames | [{who}.md]({who}.md) |")
        t = [f"# {sk['name']}\n", f"{sk['tier']} skin. Look: {sk['look']}.", f"\nRound it: {sk['extra']}\n",
             f"Attach the fighter's own strip (`assets/duels/source/v2/{V.FOLDERS[sk['fighter'] - 1]}/`) to every prompt: the new one is traced over it, pose for pose.",
             f"Save each strip in `{folder}/`, run `python3 tools/skin_art.py {sk['slug']}`, upload `assets/duels/v2/skins/{sk['id']}_1.png` and paste the id into `duels/shared/SkinDesigns.lua`.\n",
             "Strips whose base frames are not drawn yet are left out on purpose: draw the fighter's own first (`docs/sprites/" + who + ".md`).\n", "## Strips\n"]
        for a in ready:
            k = len(at[V.BRIEF[a]])
            t += [f"### {who}_{sk['slug']}_{a}.png\n", f"{k} frames, {k * 128} x 128. Base strip: `{V.BRIEF[a]}.png`.\n", "```text", PROMPT.format(look=sk["look"], anim=a, n=k), "```\n"]
        t.append("## Cutscene pictures\n")
        for a, size in L.STILLS.items():
            t += [f"### {who}_{sk['slug']}_{a}.png\n", "```text", STILL.format(size=size, look=sk["look"], what=a.replace("_", " ")), "```\n"]
        open(os.path.join(out, who + ".md"), "w", encoding="utf-8", newline="\n").write("\n".join(t))
    open(os.path.join(out, "README.md"), "w", encoding="utf-8", newline="\n").write("# Signature skins\n\nMade by `tools/skin_prompts.py`. **No signature skin is drawn yet**, so none is shown or sold in the game.\n\n| Skin | Tier | Strips drawn | Can be drawn now | Prompts |\n|---|---|---|---|---|\n" + "\n".join(rows) + "\n\nA rank reward skin (LANTERN CHAMPION, one gold-and-red armour for every fighter) is the 18th design in the brief. It needs 17 more sets of strips, so it waits until these are in.\n")
    print(len(rows), "skins")


if __name__ == "__main__":
    main()
