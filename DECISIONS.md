# Decisions made during the UI redesign (overnight job)

Newest screens at the bottom. Each one can be undone; the last words of an entry say how.
"Not sure" = please look at these first.

## Not sure (look at these first)
- **Nothing was seen in Roblox Studio.** This job ran in the cloud without Studio. Every picture comes from the test renderer, which
  draws the real UI code but not the real engine. Buttons lift by a negative `UIPadding`: check that in Studio. Undo: `Theme.Dress`.
- **No place version was saved.** That needs Studio. Every screen is a git commit instead (`UI: <screen> done`).
- **Pushed only when you said so**, never by itself.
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
- The CPU bout is on the home page all the time (the owner asked, December 24); your fighter is on your card. The party card moved up under it, so the floor is clear.
- The tagline is "WIN THE WISH" (the story's prize).

## Play
- Modes are in groups with one colour each: casual blue, ranked gold, solo red, practice and friends plum (`DuelConfig.UiGroups`).
- START is gold: it is the one main action. CPU LEVEL shows only for the two modes that use it (VS CPU and TRAINING).
- The bout in the preview is labelled CPU.

## Character select
- The story sits under the roster, not in the right panel: some are 225 characters long and did not fit there.
- The rival stands under the moves; pointing at a move shows what it does there instead.
- No LOCKED IN stamps and no second cursor online: the server does not tell one player what the other is choosing.
- Roster six across; difficulty is one to three pips on each tile.

## Battle HUD
- Portraits fill their frame and are cut by it, at a whole-number scale (they were tiny). COUNTER, GRAB, BREAK and so on stamp in the
  middle of that side's half, not in the middle of the screen: both players can get one at the same moment.
- Ranks show beside the name only online, and only for a player who has a rank.
- The key line shows in your first two matches (your wins + losses). After that the keys are in PAUSE. No switch for it in SETTINGS:
  it could not be saved without a new field on the server, and this job may not touch the server. **Not sure**: say if you want one.
- There is no revive bar: 2V2 has no reviving.

## Results
- Grabs and perfect blocks are counted by each player's own game from the marks the server already sends. Undo: `CombatHud.Tally`.
- The XP is one total beside your level bar, so each reward line is short. More than five lines scroll slowly round.
- On a phone the winner's quote is left out, so the numbers stay big enough to read.

## Pause
- LEAVE MATCH is only the name online; against the CPU it is QUIT TO MENU. The warning still comes from the server's own rules.
- The move list is not on phones: the buttons need the whole screen there.

## Matchmaking
- The panel shrinks to a slim pill after 5 seconds, so you can see the practice hall; it opens again when CPUs can fill in.
- No estimated wait and no "players online": the game does not know them. No ACCEPT / DECLINE: the server starts the match by itself.
- MATCH FOUND! does not show your rival yet: the server only tells who it is once the match exists. The versus screen follows 2 seconds later.

## Versus and round stamps
- VS, ROUND, FIGHT!, K.O., PERFECT, TIME and DRAW are drawn in blocks (`PixelWord.lua`), because Roblox stops words at size 100.
- Ranks stand in the top corners, so the rivals' line never covers them. 2V2 shows only the two names a side, with no title line.

## Loading and title
- A small loading screen of our own (`duels/first`) shows before Roblox's: a lantern that fills with the real progress. It leaves by
  itself after 45 seconds, so a failed picture can never lock anyone out. The title can be pressed away after 2.5 seconds.

## Map select
- The stage you point at is the page's background, live, with the two fighters on its floor. On squarer screens the fighters are hidden.
- No voting (the server has none) and no line about hazards (no stage has any).

## Tidy pass
- "NOT UPLOADED YET: 1 SOUND" in SETTINGS is shown to you only, never to players.
- The battle pass says "35D 23H LEFT (20 DEC)": the longer line ran into the season's name.
- Tutorial: six lanterns, one for each of its six steps.
- Toasts leave after 3 seconds and only one shows at a time: a new one takes the old one's place.
- Party: no ready ticks (the server has none).
- Phones: a page's title is only its words, without the red mark, and keyboard hints never show on touch screens.

## Fighter size and feedback
- Size: re-cut from the original drawings, not stretched in the game (stretched pixels come out uneven). Measured from the top of the head to the feet; swords, slashes and hair that would leave the frame are pressed in, bodies never.
- PIP and VESPER stay a touch shorter: a cap and a low stance, their heads and bodies match the others.
- Roblox has no "like" window for games, so none is faked: the rate-and-comment window is used, with one line saying where the thumbs up is. No reward is given for rating, liking or joining.

## Analytics
- Roblox allows 10 funnels, the brief had 24: the ten that answer the most are real funnels, the rest are one event (`FlowStep`) read as bars. The four online modes and matchmaking are ONE funnel, split by its Mode field.
- FIRST WIN is an event, not a first-visit step: Roblox fills in missed earlier steps, so it would have looked as if everyone had won.
- Players who were here before this update never enter the first-visit funnel.
- The owner's page counts by UTC day.

## The PIXELCLASH Shorts
- No SKIN REVEAL: skins stay hidden until after the public release. "Every ultimate" is 15 and says so: LIN and GRIMHOLD wait for their art.
- A fighter's pixel is drawn 3, 4, 5 or 6 pixels wide, never in between, so a zoom is a step, not a glide.
- The damage numbers behind our words are left out of the picture; everything else is as the game drew it. The computer is always labelled CPU.
- Words the owner would seem to say are only what the owner wrote in the brief (a CS student who made this game).

## SUMI and ODETTE
- LIN's progress (mastery, wins, ending) goes to SUMI, as HAYATE's went to RIME. The PLUM BLOSSOM skin keeps its id, so whoever owns it still does; it has no art for SUMI yet and skins are hidden.
- THE HAND lands about half a second after she points, where the foe stood: step away and it misses.
- The grown doll is only drawn: the server knows one fighter, and the blows are SUMI's. She can not be hit and does not block the way.
- HEART BLAST is short and fat, from the chest, so it is nothing like VOLT's beam.

## The OG title
- A spot is taken by joining, not by finishing a match: "the first 250 players" should mean what it says. One per account, never sold, never given again.
- It opens at the release, so test visits before January 1 do not use spots up. The makers wear the tag without taking one.
- The list is one record changed in one step, so two servers can never give the same spot; if saving fails the player is asked for again until it answers.
- Under a fighter it says OG without brackets: two fighters stand close there. On a phone's home card the name is in the narrow letters, so it fits.
- The Short is spoken because the owner asked for it: a computer voice with a free licence, nobody's real voice. YOUR NAME on the screens is a stand-in, the screens are the game's.
