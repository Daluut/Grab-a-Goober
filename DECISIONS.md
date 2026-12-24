# Decisions made during the UI redesign (overnight job)

Newest screens at the bottom. Each one can be undone; the last words of an entry say how.
"Not sure" = please look at these first.

## Not sure (look at these first)
- **Nothing was seen in Roblox Studio.** This job ran in the cloud without Studio. Every picture comes from the test renderer, which
  draws the real UI code but not the real engine. Buttons lift by a negative `UIPadding`: check that in Studio. Undo: `Theme.Dress`.
- **No place version was saved.** That needs Studio. Every screen is a git commit instead (`UI: <screen> done`).
- **Nothing was pushed.** As you asked. All commits exist only in the cloud session until you say "push".
- **Your own two colours are a little deeper under words** (`Theme.Fill`): white text on the pure red or blue is hard to read.
- **The phone Home keeps its grid of buttons**, not one column: you asked earlier for a page that fills the whole phone.

## Your earlier wishes that win over the brief
- No SKIP button on cutscenes, so none on the versus screen either. No SKINS strip in character select until after the release.
- Defeated fighters use their downed sprite. Fighters stand still in menus (no sway, no bob).
- Phones have their own pages (`Mobile*.lua`), with Roblox's own buttons kept free.

## Design system
- **Every screen is a 640 x 360 canvas of UI pixels** and one UI pixel is a whole number of screen pixels (`Theme.U`). No `UIScale`:
  it blurs pixel art. A half step (2.5) is allowed when the whole number would waste more than 15 % of the height
  (`DuelConfig.UiCanvas.Half`; 1 = never).
- **Press Start 2P for names, numbers and buttons, Montserrat for sentences.** Text that does not fit in 8 px letters turns to
  Montserrat by itself. On phones nothing is smaller than 14.
- **Frames are drawn in code** (hard edge, two bevels, cut corners). `DuelConfig.UiArt` has a slot per frame for a 9-slice picture later.
- **Only true things are shown.** The game has no ready states for parties, no accept / decline, no map votes and no gems, so the
  screens do not show them.

## Home
- TRAINING left Home: it is a mode, so it is in PLAY with the others. Undo: `Options` in `MainMenu.lua`.
- After 20 s without input the menu slides off and a CPU exhibition shows; any key brings it back (`DuelConfig.UiMotion.Away`).
- The tagline is "WIN THE WISH" (the story's prize).

## Play
- Modes are in groups with one colour each: casual blue, ranked gold, solo red, practice and friends plum (`DuelConfig.UiGroups`).
- START is gold: it is the one main action. CPU LEVEL shows only for the two modes that use it (VS CPU and TRAINING).
- The bout in the preview is labelled CPU.
