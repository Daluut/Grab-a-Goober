# PIXEL CLASH UI redesign: report (December 24)

Every screen in the brief is built. **None of it has been seen in Roblox Studio yet**: the job ran without Studio, and the pictures
come from a test renderer that runs the real UI code. Before / after: `screenshots/before/` and `screenshots/`.

## Test this first (about 10 minutes)
1. Pull, then **restart `rojo serve`**: the project file has a new folder, so an old one will not show the loading screen.
2. Press Play. You should see the lantern loading screen, then the title, then Home with the CPU bout.
3. Press PLAY, point at each card, start VS CPU, pick a fighter, pick a stage. The stage behind the page changes as you move.
4. In the fight look at the bars, the names, ROUND, K.O. and the results.
5. Go into CASUAL 1V1 and wait: the queue panel shrinks to a small pill after 5 seconds. Then press CANCEL.
6. Open SHOP, BATTLE PASS, PROFILE, LEADERBOARDS, RANKED, SETTINGS, PARTY and REPORT. Look for small, cut or missing words.
7. Press a few buttons slowly: they lift when you point at them and sink when pressed. This is the thing I trust least without Studio.
8. In Studio's device emulator, try a small phone and a tablet: Home, PLAY, a fight, and the button editor in SETTINGS > TOUCH.

## Screens
| Screen | State | Pictures in `screenshots/` |
|---|---|---|
| Loading, title | done | `loading_*`, `title_*` |
| Home | done | `home_*` |
| Play | done | `play_*` |
| Matchmaking, match found | done | `matchmaking_*`, `match_found_*` |
| Character select | done | `select_*` |
| Map select | done | `map_select_*`, `map_random_desktop` |
| Versus | done | `versus_*`, `versus_2v2_desktop` |
| Fight 1V1, 2V2 | done | `hud_1v1_*`, `hud_2v2_desktop` |
| Round, K.O. | done | `round_*`, `ko_*` |
| Pause | done | `pause_*`, `pause_training_desktop` |
| Results | done | `results_*` |
| Ranked, leaderboards | done | `rank_*`, `leaderboards_*` |
| Battle pass, shop | done | `battlepass_*`, `shop_*` |
| Profile, progress, settings | done | `profile_*`, `progress_*`, `settings_*` |
| Tutorial | done | `tutorial_*` |
| Party, invites | done | `party_*`, `invites_*` |
| Report, leave warning, toasts | done | `report_desktop`, `confirm_desktop`, `toast_*` |
| Credits, touch button editor | done | `credits_*`, `touch_editor_phone` |

Different from the brief on purpose: phones keep a full page of buttons on Home (you asked for that), no SKIP on versus, no skins.

## Decisions I am least sure of (all of them: `DECISIONS.md`)
1. Two of your colours are a little deeper under white words, so they can be read.
2. The key line shows in the first two matches only and has no switch in SETTINGS: a switch could not be saved without changing the server.
3. MATCH FOUND! does not show the rival; the server only tells who it is when the match exists. The versus screen shows them 2 seconds later.
4. Map select has no voting, and the party page has no ready ticks: the game has neither.
5. A tablet uses the computer layout at a smaller scale, with free space around it.

## What was tested, and how
- 5715 automatic checks on the game code, all passing: buttons, pages, fights, rewards, saving, and a scan for blank buttons, hidden words,
  small words and small buttons on the phone pages.
- Looked at by eye in pictures: 1920x1080, phones 640x360, 852x393 (with a notch) and 932x430, and a tablet 1180x820.
  667x375, an unfolded phone and 1366x768 are only checked by the tests.
- **Not tested**: anything in Roblox itself, so frame rate, a real gamepad, real touch and two real players online.

## Known faults and reverts
- No screen was reverted. No known fault is left open.
- No Studio place version was saved (it needs Studio); every finished screen is a git commit.
- 32 sounds have no upload yet, so similar ones play.

## ART I NEED
Nothing here blocks the game: each piece has a stand-in drawn in code. Put files in `assets/ui/<group>/`, PNG, transparent, no smoothing.

| Piece | Size in UI pixels | Files | Now |
|---|---|---|---|
| Frames: panel, raised panel, inset, button (normal, hover, pressed, off, selected) | 24x24, 8 px corners | `frames/panel.png`, `raised.png`, `inset.png`, `button_<state>.png` | drawn in code |
| Banner and tab frames | 48x16 | `frames/banner.png`, `tab.png`, `tab_on.png` | drawn in code |
| Icon set | 16x16 and 32x32 | `icons/<name>_16.png`, `<name>_32.png` | pixel icons in code |
| Rank emblems, every tier and division | 32x32 and 64x64 | `ranks/<tier>_<division>.png` | pixel emblems in code |
| Keycaps: keyboard, mouse, gamepad, touch | 16x16, wide 32x16 | `keys/<key>.png` | drawn in code |
| Portrait frames | 56x56 | `portraits/frame_<colour>.png` | drawn in code |
| Logo | 320x128 | `logo/logo.png` | your logo is in |
| Mode card art | 160x64 each, 9 modes | `modes/<mode>.png` | fighter heads |
| Title art | 640x360 | `title/title.png` | stage and fighters |
| Season art, rarity frames | 184x122, 64x64 | `pass/season1.png`, `pass/<rarity>.png` | drawn in code |
| Per fighter: tile 48x48, fight portrait 64x64 in 4 damage states, bust 128x128, full 256x256 | see left | `fighters/<name>_<piece>.png` | cut from your sprites and pictures |
| New sprites for LIN, GRIMHOLD and TESSHIN | as the other fighters | strips and big 5 | their old art |

### Prompts
Start every prompt with: *"Crisp 16-bit pixel art, hard square pixels, no smoothing, no gradients, no text, transparent background. Night
festival mood: ink black, deep plum, red, lantern gold, a little cyan."* Then add:
- **Frames**: "A sheet of square interface frames for a fighting game: panel, raised panel, sunken panel, and one button in five states. Dark plum, ink outline with cut corners, thin light edge on top, flat middle so it can stretch."
- **Banner and tabs**: "Three wide interface strips: a slanted title banner, a tab, and the same tab lit red. Flat middle so they can stretch."
- **Icons**: "A grid of simple one-colour icons, each readable at 16 pixels: swords, two people, star, shop, trophy, person, medal, gear, book, heart, coin, lock, shield, burst, arrow."
- **Rank emblems**: "Nine emblems from lowest to highest: paper, wood, bronze, silver, gold, jade, a red lantern, a crowned lantern, a blazing violet lantern. Same size, front view, bold outline, space under each for one to three small pips."
- **Keycaps**: "Small cream keycaps with a dark edge, blank faces: a square one, a wide one, a mouse, a round gamepad button, a fingertip."
- **Portrait frames**: "Square portrait frames with an empty middle, ink outline and cut corners, in red, blue, gold and plum."
- **Mode cards**: "Nine wide scenes without people: a duel ring, a ring for four, a champion's gate, a double gate, a row of arcade lanterns, a training dummy, a wooden practice hall, a scroll with footsteps, a locked garden."
- **Title**: "A moonlit shrine festival, one last lit lantern in the middle, empty dark space on the left for a logo. 16:9, solid background."
- **Season and rarity**: "One large glowing lantern on a dark altar" and "Four square item frames: grey, blue, violet, gold, each a little richer."
- **Fighters**: attach the fighter's current sprite and ask for "the same character, same face, same colours: head tile, head in four states (fine, hurt, badly hurt, beaten), bust, and full figure."
