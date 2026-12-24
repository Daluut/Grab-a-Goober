# PIXEL CLASH: tracking plan

What the game counts, where in the code, and where you read it. Every name below is in `duels/shared/AnalyticsConfig.lua`; a word that is not in its lists is never sent.

Contents: 1 How it works, 2 Roblox's limits and what they changed, 3 Funnels, 4 Short flows, 5 Events, 6 Coins, Robux, progression, 7 Allowed values, 8 Not possible, 9 Scripts changed, 10 Test results, 11 Your guide

## 1. How it works
- The game calls `Track` (`duels/server/Track.lua`) where a thing really happens. `Track` decides which step or event that is and hands it to `Analytics` (`duels/server/Analytics.lua`), which checks it and sends it to Roblox.
- A player's screen may only tell what a screen knows (opened, looked at, pressed, frame rate): one message, `Net "Ui"`, at most 2 a second and 40 things a minute per player. Steps marked **S** below are the only ones it may name. Wins, purchases, rewards, ranks and penalties come from the server alone.
- No name, id, chat or report text is in any field. Errors are sent as the script's name and a type, never the message.
- Every call is guarded. If Roblox's service fails, the game does not notice.
- Nothing is sent from Studio. To see it work there, set `Debug = true` in `AnalyticsConfig.lua`: every event is printed to Output. Set it back to `false` before you publish.
- "Who" is device, input and new or returning in one word, e.g. `Phone Touch New`. New = has never finished the first step before.

## 2. Roblox's limits and what they changed
| Limit | What was done |
|---|---|
| 10 funnels per game | The 24 funnels in the brief became 10 real funnels and 12 short flows (event `FlowStep`) |
| 3 fields per event | Device, input and new are one word (`Who`), added where a field is free. It is not on every event |
| A funnel's fields count only from its first step | Fields are the ones known then |
| An earlier step that was missed is filled in when a later one arrives | FIRST WIN is an event, not a step: it can come after the second match. A skipped tutorial looks finished in the first-visit funnel, so read `TutorialSkipped` beside it |
| 120 requests a minute per server, plus 20 per player | At most 100 + 18 per player are sent. The rest waits a moment; coins and purchases go first |
| 100 event names, 8,000 combinations of field words | 36 names. The largest list has 3,850 combinations |

## 3. Funnels (10)
**S** = told by the screen, everything else by the server.

| Funnel | Steps | Fields | Counted | Question |
|---|---|---|---|---|
| Onboarding (Roblox's own first-visit funnel) | 1 Joined, 2 Loaded **S**, 3 TitlePassed **S**, 4 HomeShown **S**, 5 TutorialStarted, 6 MoveDone, 7 AttackDone, 8 DefendDone, 9 AbilitiesDone, 10 UltimateDone, 11 TutorialFinished, 12 FighterPicked, 13 MatchStarted, 14 MatchFinished, 15 SecondMatch | Who | once per player, ever | Where do new players stop? |
| Tutorial | 1 Opened, 2 Move, 3 Attack, 4 Defend, 5 Abilities, 6 Ultimate (the practice fight begins), 7 Finished | Who, first time Yes/No | every play | Which lesson is too hard or dull? |
| Match (Casual and Ranked, 1V1 and 2V2, and matchmaking) | 1 ModePicked **S**, 2 FighterLocked, 3 QueueStarted, 4 MatchFound, 5 ServerReady, 6 VersusShown, 7 RoundOne, 8 MatchFinished, 9 PlayedAgain | Who, Mode, Solo/Duo | every search | How many who want to play get a full match? Filter by Mode for each of the four |
| Ranked | 1 LockedSeen **S**, 2 Unlocked, 3 to 7 Placement1 to 5, 8 FirstRank, 9 FirstPromotion, 10 Gold, 11 Lantern | Who, Mode | once per season, 1V1 and 2V2 apart | Do players stay for ranked? |
| Arcade | 1 Started, 2 to 7 Stage1 to Stage6 (6 = arcade complete) | Who, Fighter | every run | Which stage stops them? |
| Shop | 1 Opened **S**, 2 TabOpened **S**, 3 Previewed **S**, 4 BuyPressed **S**, 5 ConfirmShown **S**, 6 Bought | Who | every visit | Do lookers buy? |
| Robux | 1 Shown **S**, 2 BuyPressed **S**, 3 PromptShown **S**, 4 Paid (the receipt), 5 Granted | Who, Product | each time | Which product loses people at Roblox's window? |
| BattlePass | 1 Opened **S**, 2 Previewed **S**, 3 FreeClaimed, 4 PremiumShown **S**, 5 BuyPressed **S**, 6 PremiumBought | Who, Season | once per season | Does the pass sell? |
| Group | 1 PromptShown **S**, 2 Answered **S**, 3 Joined (the server asks Roblox) | Who, From | each prompt | Does the prompt work, and where? |
| Session | 1 Joined, 2 HomeShown **S**, 3 PlayOpened **S**, 4 MatchStarted, 5 ThreeMatches, 6 TenMatches | Who | every visit | How long do people keep playing? |

An online search that moves to another server goes on as the same funnel there (kept in the profile for 3 minutes).

## 4. Short flows (event `FlowStep`: Flow, "number Step", Detail)
Read them on the Explore page as bars per step.

| Flow | Steps | Detail |
|---|---|---|
| VsCpu | Started, RoundOne, Finished, Won | the CPU's level |
| Training | Opened, DummyChanged, HitboxesOn **S**, TwoMinutes | what the dummy does |
| Select (CHARACTERS and picking) | Opened **S**, Browsed **S**, MoveRead **S**, Locked **S** | picked by RANDOM Yes/No |
| Report | Opened **S**, CategoryPicked **S**, NoteTyped **S**, Submitted | where from, the category |
| Party | InviteSent, InviteReceived, Accepted, Joined, QueuedTogether, FinishedTogether | none |
| Leave | Pressed **S**, Warned **S**, Stayed **S**, Left | the mode |
| Missions | Viewed **S**, FirstDone, AllDone | none |
| Settings | Opened, TabOpened, Changed, KeyChanged, TouchEdited (all **S**) | the tab |
| Board | Opened, TabChanged, OwnRowSeen (all **S**) | the board |
| Profile | Opened **S**, LookChanged | the slot |
| Skins | Previewed **S**, Bought, Equipped, UsedInMatch | silent until skins are released |
| PassTiers | Tier10, Tier25, Tier50 | none |

## 5. Events
| Event | Fields | Value | Fires in | Question |
|---|---|---|---|---|
| FighterPicked | Fighter, Mode, by RANDOM | 1 | `Track.Picked` | Who is played? |
| FighterResult | Fighter, Mode, Win/Loss/Draw | 1 | `Track.Finished` | Who wins too much? |
| FighterMatchup (ranked) | `KAGE_TESSHIN`, result of the first | 1 | `Track.Finished` | Which pairing is unfair? |
| SkinUsed | Fighter, Skin | 1 | `Track.Started` | later |
| MapPicked | Map, Mode, chosen by the player | 1 | `Track.Started` | Which maps do people choose? |
| MapResult | Map, Mode, Length | seconds | `Track.Finished` | Do matches drag on one map? |
| MatchFinished | Mode, Length, KO/Time/Leave/Draw | seconds, once per match | `Track.Finished` | How do matches end? |
| MatchStat | Stat, Fighter, Mode | the match's total | `Track.Finished` | Are grabs, blocks, ultimates used? |
| AbilityUse | Q/E/R, Fighter, Mode | uses in the match | `Track.Finished` | Which move is ignored? |
| Rematch | Mode, Yes/No | 1 | `Track.Rematch`, `Track.Out` | Do they want more? |
| Leave | Mode, Versus/Round/Results, cost them something | 1 | `Track.Out` | Where do people quit? |
| AfkKick, MatchDodge | Mode | 1 | `Track.Out`, `Track.Penalty` | |
| QueueTime | Mode, Wait | seconds | `Track.Found` | Is the wait too long? |
| QueueCancelled | Mode, Wait | seconds | `Track.QueueLeft` | When do they give up? |
| QueueCpu | Mode, Wait | seconds | `Track.QueueCpu` | How many take CPU fighters instead? |
| ContinueUsed | Fighter, CPU level | the stage | `Track.Continue` | |
| FirstWin | Mode, Who | which match it was | `Track.Finished` | How long until a new player wins? |
| TutorialSkipped | the step, Who | 1 | `Track.TutorialSkipped` | |
| ReportSubmitted, ReportCancelled | Category or step, From | 1 | `Track.Reported`, `Track.Ui` | |
| PenaltyApplied | Leave/Disconnect/Away/Dodge, Mode | 1 | `Track.Penalty` | |
| BehaviourScoreBand | under 50, 50-70, 70+ | 1, on crossing | `Track.Penalty` | |
| GroupStatus | in the group or not, Who | 1, once per player | `Track.Joined` | |
| GroupJoined | From, Who | 1 | `Track.Ui` (Roblox asked) | |
| FriendInvite | Sent/Accepted/Declined/Expired | 1 | `Track.Invited`, `InviteAnswer` | |
| ShopAction | step, Tab, Rarity | 1 | `Track.Ui` | What do they look at? |
| ItemBought | Item, Currency | price | `Track.Bought` | What sells? |
| RobuxPurchase | Product, Kind, Who | Robux (0 for a pass: Roblox does not say) | `Track.Granted` | |
| PromptCancelled | Product | 1 | `Track.PromptCancelled` | |
| ButtonClicked | Screen, Button | presses, sent at most every 30 s | `Track.Ui` | What is never pressed? |
| ScreenViewed, ScreenTime | Screen, (Time), Device | times, seconds | `Track.Ui` | |
| DeviceInfo | Device, Input, screen height | 1 | `Track.Ui` | |
| PerformanceBand | FPS, Ping, Device | fps, every 5 minutes | `Track.Ui` | Does it run well on phones? |
| ClientError | Script, type | 1, at most 5 a visit | `Track.Ui` | |

## 6. Coins, Robux, progression
- **Coins in:** MatchWin, MatchLoss, MatchBonus (perfect, comeback, VIP), FirstWinOfDay, Streak, ArcadeStage, ArcadeClear, Mission, LevelUp, Mastery, Achievement, LoginGift, BattlePass, RankReward, Tutorial, CoinPack, Refund, Club. **Coins out:** Shop, with the item. Each with the balance after.
- **Robux:** a line only when a receipt was paid AND saved, once however often Roblox repeats it. The balance after is 0, because a player's Robux are not ours to know.
- Your own test purchases and admin coins are never counted.
- **Progression:** Account level, BattlePass tier, Mastery (with the fighter), RankedOne and RankedTwo (rank), Arcade (cleared, with the fighter).

## 7. Allowed values
- Mode: Casual1, Casual2, Ranked1, Ranked2, Cpu, Arcade, Knockout, Private, Training, Tutorial (1 = 1V1, 2 = 2V2)
- Wait: 0-10s, 10-30s, 30-60s, 60-120s, 120s+. Length: 0-30s, 30-60s, 60-120s, 120-180s, 180s+. Screen time: 0-5s, 5-15s, 15-60s, 1-5m, 5m+
- FPS: under 30, 30-50, 50+. Ping: under 80, 80-150, 150-250, 250+. Screen height: under 480, 480-720, 720-1080, 1080-1440, 1440+
- Stat: MaxCombo, Damage, UltimatesUsed, UltimatesLanded, GrabsTried, GrabsLanded, PerfectBlocks
- Fighter, Map, Item, Product, Category: the game's own names, read from its data
- Screen: Main, Play, Select, MapSelect, Party, Shop, Season, Mastery, Progress, Profile, Boards, Rank, Settings, Credits, Game
- Button: the list `A.Buttons`. A test builds the whole interface and fails when a button is missing. The buttons you fight with on a phone are not counted
- Anything else becomes `Other`

## 8. Asked for, but the game has no such thing
Nothing was changed in the game for the tracking, so these cannot be counted: an ACCEPT step for a found match (it starts by itself), a map vote (`MapVoteResult`), a queue timeout (the game offers CPU fighters instead: `QueueCpu`), a reward for joining the group, a group banner on the home screen, claiming a mission's reward (it pays itself). Buying an item also puts it on, so the shop funnel has no Equipped step.

## 9. Scripts changed
- **New:** `shared/AnalyticsConfig.lua`, `server/Track.lua`, `server/Insights.lua`, `client/UiTrack.lua`. **Rewritten:** `server/Analytics.lua`
- **One-line calls added, server:** Main, Combat (perfect block), Matchmaker, CrossServer, Season, Party, Profile (a small `Track` record saved with the player), Purchases, Security (a limit for `Ui`), and `shared/DuelConfig.lua` (that limit)
- **One-line calls added, client:** Menu, Confirm, PlayScreen, CharacterSelect, ShopScreen, SeasonScreen, ProgressScreen, ProfileScreen, BoardScreen, ReportScreen, MatchScreens, GroupPrompt, SettingsScreen; the STATS page in AdminPanel
- No gameplay, price, reward or look of a player's screen changed.

## 10. Test results
Run with `python3 tests/run_duels.py luau`; about 200 of the checks are for this.

**Tested in the test engine (the game's real scripts, pretend Roblox services):**
- First visit, tutorial, online 1V1 (two players), online 2V2 (a party of two and two alone), ranked, arcade, VS CPU, training, shop, Robux, group and party: every step once, in order, right words
- The same search going on after a move to another server
- Made-up wins, purchases, ranks, joins and rubbish from a player's screen: nothing counted. A flood of messages: held to its share
- A repeated receipt counted once; a receipt that failed to save not counted until it does; the coins counted add up to the coins given
- Roblox's service failing, the shared totals failing, a fault inside the tracking: the game goes on
- No player name or id in anything sent

**Set off by calling the tracking directly, not by playing it through:** the tutorial's middle steps, ranked placements 2 to 5, first rank and promotion.

**Not tested step by step:** the battle pass, missions, settings, leaderboard, profile and pass tier steps. They use the same code as the others.

**Could not be tested here:** Roblox really receiving the events (only a published game sends them), two real servers, real purchases, real FPS and ping.

## 11. Your guide
**After the first update that has this:**
1. Creator Dashboard > your game > Analytics. Press **View Events** on a funnel or custom event page: events show there almost at once. Play a match and look for `MatchFinished`.
2. The charts fill in after about a day.
3. The main charts (visits, how many return) need about 10 daily players for a week.

**Where things are:**
| You want | Go to |
|---|---|
| Where new players stop | Analytics > Funnels > Onboarding |
| The other 9 funnels | Analytics > Funnels, pick the name. Filter or split by Custom Field 1, 2, 3 in the order of the table in part 3 |
| Fighters, maps, leaves, screens, flows | Analytics > Custom events (or Explore), pick the event, break down by a custom field |
| Coins in and out, Robux | Analytics > Economy |
| Levels, ranks, pass tiers | Analytics > Progression |
| Today, right now | In the game: **F8 > STATS** (admins only). Reloads each minute, whole game together, UTC day |

**Ten charts to look at each week:**
1. Onboarding funnel: the biggest drop is the first thing to fix
2. TutorialSkipped by step
3. Match funnel, step 3 to 4, by Mode: are there enough players to be found?
4. QueueTime average by Mode, beside QueueCancelled
5. Session funnel: how many play three matches
6. FighterPicked by Fighter
7. FighterResult for Ranked1: anyone far from half wins needs a look
8. Leave by Phase and Mode
9. Shop funnel, then Robux funnel by product
10. PerformanceBand by Device, beside ClientError

Two weeks of numbers tell you more than two days. With few matches a win rate means little: wait for about 100 per fighter.

Roblox's pages this follows: [funnels](https://create.roblox.com/docs/production/analytics/funnel-events), [custom events](https://create.roblox.com/docs/production/analytics/custom-events), [fields](https://create.roblox.com/docs/production/analytics/custom-fields), [economy](https://create.roblox.com/docs/production/analytics/economy-events), [limits](https://create.roblox.com/docs/production/analytics/event-types).
