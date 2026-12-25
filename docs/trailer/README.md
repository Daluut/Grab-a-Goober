# Trailer and TikToks

**No video is made yet.** They have to show the real game, and it can only be recorded in Roblox (Studio or the published game). You film the clips in the list, one command does the rest.

## How
1. Play in Studio at 1920 x 1080 (or full screen), graphics on HIGH. Record with OBS or the Windows Game Bar (Win + Alt + R), 60 frames a second, with the game's sound.
2. **F6** takes the fight HUD out of the picture and puts it back (Studio and admins only).
3. Save each clip in `videos/clips/` under the name below. Make it longer than needed: the END is used, so stop right after the hit lands. To start elsewhere: `videos/clips/starts.json`, for example `{ "ult_volt": 3.5 }`.
4. Run `python tools/trailer.py` (needs ffmpeg and Pillow). It makes every video whose clips are all there, with captions, music, end card and a cover picture, and puts them in `videos/pixel_clash_videos.zip` with the post texts. `--list` shows what still has to be filmed.

Order, seconds and words of every video: `docs/trailer/edits.json`. Music is the game's own.

## Clips to film
| Clip | What | F6 |
|---|---|---|
| `title.mp4` | The title screen from the first frame until any key is pressed. | off |
| `wall_ko.mp4` | A close last round, both under a quarter health, ending in a K.O. in slow motion. | off |
| `swing_kage.mp4` | KAGE rushing in with J J J and S+K. | ON |
| `heavy_grimhold.mp4` | GRIMHOLD landing W+K and a heavy hit, the ground cracking. | ON |
| `ability_seiryu.mp4` | SEIRYU using Q then E at range. | ON |
| `ability_marlo.mp4` | MARLO using Q then E. | ON |
| `stages.mp4` | Walk to both edges of three stages, about 3 seconds each: Neon Rooftops, Sunken Temple, Shattered Realm. | ON |
| `ult_volt.mp4` | VOLT's whole ultimate, from the press to the last blow. | ON |
| `ult_aurel.mp4` | AUREL's whole ultimate, from the press to the last blow. | ON |
| `ult_kodi.mp4` | KODI's whole ultimate, from the press to the last blow. | ON |
| `team_2v2.mp4` | A 2v2 with four fighters busy at once. | off |
| `select.mp4` | Moving through eight fighters on the character select, about one a second, then LOCK IN. | off |
| `versus.mp4` | The versus screen of two rivals (KAGE and TESSHIN), whole. | off |
| `grab_break.mp4` | A grab that is broken: BREAK! shows. | off |
| `perfect_block.mp4` | Blocking a full string, then punishing it. | off |
| `phone.mp4` | A fight recorded on a real phone, touch buttons visible. | off |
| `rank_up.mp4` | A rank up on the results screen. | off |

## Videos
| Video | Shape | Length | Shots |
|---|---|---|---|
| trailer | 1920 x 1080 | about 50 s | title, swing_kage, heavy_grimhold, ability_seiryu, ability_marlo, stages, versus, team_2v2, perfect_block, ult_volt, ult_aurel, rank_up, wall_ko |
| tiktok_1_close_ko | 1080 x 1920 | about 12 s | wall_ko |
| tiktok_2_pick_your_main | 1080 x 1920 | about 14 s | select, versus |
| tiktok_3_ultimates | 1080 x 1920 | about 18 s | ult_kodi, ult_volt, ult_aurel |
| tiktok_4_how_to_beat_grabs | 1080 x 1920 | about 16 s | grab_break, perfect_block |
| tiktok_5_on_a_phone | 1080 x 1920 | about 14 s | phone |

Film only what the game shows: no CPU passed off as a player, no skin that is not in the game.

## The cinematic release trailer (JANUARY 1)
`tools/cinematic_trailer.py` is a second, separate trailer: animated from the game's own art, not recorded gameplay (its end card says so).
It has no sound; the owner adds a song. At 120 bpm the tall one is 39 s and the wide one 42 s (it ends on JOIN THE COMMUNITY, PIXEL CLASH OFFICIAL, `COMMUNITY` in the file), cuts fall on beats (every 0.5 s, some quarter-second runs) and the drop is at 8.0 s.
- `python tools/cinematic_trailer.py wide` (1920 x 1080) or `tall` (1080 x 1920); output in `videos/out/` (not in git)
- `--bpm 140` re-times the whole video to a song of that speed (the drop is always on beat 16)
- the date is `DATE` near the top of the file

Sound effects: `python tools/trailer_sound.py wide` / `tall` (after the video; same `--bpm`) writes `_sfx.mp4` next to it: effects only, no music.
Banners: `python tools/key_art.py` writes `banner_youtube.png` (2560 x 1440) and `banner_game.png` (1920 x 1080).

## The five YouTube Shorts (`tools/shorts/`)

Tall 1080x1920, 60 fps. The music and the pixel sounds are made by `tools/shorts/chip.py`: five original 8-bit tunes at
150 beats a minute, nothing sampled, so no copyright claims to expect. Cuts and big hits are timed to the beat. The gameplay in them is filmed from the game's own client and
server code running in the test engine (you against the CPU, health bars, damage and K.O. as the game decides them);
the camera, headlines and sound are added on top. It is not a recording from inside Roblox.

| Short | What it is | Upload |
|---|---|---|
| `short_1_comeback` | a real match: VOLT at 32 HP against NYX's 96, and still wins | Dec 27 |
| `short_2_which_ultimate` | seven ultimates, "comment your number" | Dec 28 |
| `short_3_who_are_you_maining` | seven fighters, a portrait and their moves | Dec 29 |
| `short_4_8_arenas` | a fight in each of the 8 arenas | Dec 30 |
| `short_5_tomorrow` | launch eve: says TOMORROW, so only on Dec 31 | Dec 31 |

Again from nothing: `bash tools/shorts/make.sh film`, then `bash tools/shorts/make.sh` (needs luau, ffmpeg, Pillow,
numpy). The videos land in `videos/out/` (not in Git).

## Five more, Dec 26 to 30 (`tools/shorts/shorts2.py`)

Made the same way (the game's own code against the CPU, five more original tunes). Each says how many days are left, so each belongs to its day.
Art that waits for its upload is drawn from the files (`art()` in `film.luau`).

| Video | What it is |
|---|---|
| `dec26_whose_eyes` | a quiz: whose eyes, A, B or C; the last round is left open for the comments (B, VESPER) |
| `dec27_before_after` | the same moves with the old art above and the new art below |
| `dec28_1_hp` | a real match: PIP is 17 HP from winning, VESPER wins with 1 HP left |
| `dec29_marlo` | MARLO and his new moves |
| `dec30_who_wins` | five match-ups to argue about, then KAGE against VESPER settled in a real match |

Again: `bash tools/shorts/make.sh film jobs_2.txt`, then `SET=2 bash tools/shorts/make.sh` (`ONLY="3"` for just one). A new film of a
match goes another way: `d7` and `d8` are kept (`matches_2.tar.xz`), unpack them over the new ones in `videos/film/`.

## The trailer and the Roblox game page video (`tools/shorts/roblox_trailer.py`)

Two lengths of one trailer, 1920 x 1080, 60 fps: `roblox_trailer_long.mp4` (38 s, for YouTube and the rest) and `roblox_trailer_page.mp4` (29 s, for the
game page). Effects only; the `_game_music` files add the game's own battle theme. Three ultimates, logo, character select, SUMI against GRIMHOLD, abilities,
eight arenas, 2V2, ultimates, then SUMI's K.O. Films: `make.sh film jobs_3.txt` to `jobs_7.txt`, then unpack `matches_3`, `matches_4` and `matches_7.tar.xz` into `videos/film/`.
`python3 tools/shorts/roblox_trailer.py all page|long`. The first version (LIN, old GRIMHOLD) is `roblox_trailer.mp4`: do not upload it.
Roblox's rules (creator docs, Thumbnails, and the help centre): at most 30 s; real gameplay; camera work and a logo are fine; little text and only about the game;
no claims, no offers, no voice, no songs with words; people review it; 3 uploads a month. So it has no date and no "play now". Upload: Creator
Dashboard > the game > Configuration > Places > the place > Videos.
The clips are drawn from the game's own code in the test engine (`make.sh film jobs_3.txt`), not recorded in Roblox. If the reviewers turn it down
for that, film the same shots in Studio (F6 = clean picture).

## Fight thumbnails (`tools/fight_thumbs.py`): use these
Eight, 1920 x 1080, under 0.2 MB, no words: `videos/out/thumbnails/fight_01..08_*.png`. Staged pictures from the fighters' own frames, one pixel size in the whole picture.

## The first ten, with words (`tools/thumbnails.py`)

Ten, 1920 x 1080, under 3 MB, in `videos/out/thumbnails/`, from the fighters' full-size pictures (`tools/big_art.py`). Two to five can be active on the
home page at once; Roblox then shows each player the one that works best. LIN and GRIMHOLD are not on them (old art).

## The PIXELCLASH Shorts (`tools/shorts/shorts4.py`, `kit4.py`)

26 tall videos to the owner's brief (no end cards, words kept clear of the apps' buttons, whole-number pixels). What to post, captions, hashtags, order, shot lists
and how to make them again: `docs/trailer/SHORTS.md`. They replaced the five `tease_*` videos (`shorts3.py`), but still use their films (`jobs_3.txt`, `jobs_4.txt`).
