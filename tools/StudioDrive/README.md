# StudioDrive — testing the game in Studio from a script (Windows)

Drives Roblox Studio's Play session (Server & Clients, 1 client) from Git Bash: runs Luau in
the Server or client command bar, reads results back from Studio's log files, takes window
screenshots. Built for the animation overhaul's live gait tests.

**Only ever in a Play session.** The place is Team Create: never build or test in edit mode.

| script | what it does |
|---|---|
| `cmd.sh "code" Title` | pastes code into that window's command bar and runs it (Ctrl+Enter) |
| `qlog.sh TAG [n]` | last n log lines tagged `[TAG]` (plus script errors) |
| `unlock.sh Title` | a fresh Play window asks once "only paste code you trust": answers it |
| `replay.sh` | stop Play, start it again (fresh scripts from Rojo), unlock both bars, spawn the test body (`TEST_LEGS=MangyHoundLegs`), side camera on it |
| `livetest.sh [noreplay]` | `replay.sh` + measure the drive below; prints per-gait slip stats. GLIDE lines: a foot dragged over 2 studs; over 160 from the camera, that is only the body not being animated |
| `srv_drive.luau` / `srv_drive2.luau` | server: spawn the test body on a floor at y=600 / drive it: walk 6, run 15, sprint 22, stop, circle, stand, jump |
| `srv_go.luau` | server: walk straight at `_G.WS` |
| `cli_measure2.luau` | client: per-gait footfalls, slips (foot slid >0.1 stud while touching the floor), drift, sink; measured at the end of the render step with joint maths |
| `cli_foottrack.luau` | client: one foot (`_G.TRACK_LEG`) frame by frame: height, world move, root-relative z, hip give |
| `cli_cam2.luau` | client: side camera on the test body (Nightmares far from the camera aren't animated) |
| `corners.sh [BossId] [speed]` + `srv_titan.luau` + `cli_corner.luau` | a boss with no brain walks a square: how fast it turns at each corner, slips there and on the straights ([CORNER]; `FOR=28`) |
| `circlefight.sh BossId ...` + `srv_circlefight.luau` + `cli_circlerun.luau` + `cli_drawnturn.luau` | a real fight with the player running round the boss: attacks, hits, how far off its front they were, and how fast its root turned against how fast it was drawn turning (KEEP_AI=true; `ENRAGE=true`: Overdrive) |
| `turns.sh [Legs]` + `srv_turns.luau` + `cli_turnslip.luau` | the body does nothing but turn: how many steps slid, by kind of turn, and the frame each moved most in ([TURN]; `ROWS=true` prints the frames, `SECS=24`) |
| `strings.sh` | throws each named string in turn at one enemy that doesn't die and counts, by blow, how many touch it ([GAP]; KEEP_AI=true; `EACH=` seconds each, `WORST=1` lists the misses). A fresh Play for each run: "0 blows" means nothing was measured |
| `srv_leaplog.luau` | with that running: how far apart the two are through each leap, and how fast it goes in ([LEAP]; `_G.LEAP_FOR={Beast_Roll=true}`, `_G.LEAP_SECONDS`) |
| `ugstrikes.sh` + `srv_ugstrikes.luau` | every strike of the Underground ring at a champion standing still, by strike, how many touch ([GAP], [US]; `ROUNDS=`, `GAP=` studs, `SEQS='{"LHH","HH"}'`, `ANGLE=` of the camera). A fresh Play each time: the fight ends on its own; a "UG_Victory" row isn't a strike |
| `srv_bitecast.luau` | the companion casts its own Bite (`_G.BC_ID`) at a Scrapling six times: damage, and how far apart they are while clamped ([BC]; run cli_strikegap.luau first) |
| `cli_bitegap.luau` | with that running: at each bite or headbutt, how high the head is against the enemy's top and how far short of it ([BITE]) |
| `strikegap.sh` + `cli_strikegap.luau` | a real 40 s fight: do the blows that land touch what they hit, by blow ([GAP]; KEEP_AI=true; `ONE=true` one enemy that doesn't die, else splash on others counts; `STRING='"Combo_BrutalBoxerII"'` throws only that) |
| `cli_sliptrace.luau` / `cli_starttrace.luau` | frame by frame: a foot sliding on the floor / what the root did when a planted foot jumped |
| `cli_guess.luau` / `cli_latefit.luau` | ways of guessing where the root will be drawn, scored / whether a joint changed just before drawing shows (Transform no, C0 yes) |
| `cli_cornercam.luau` | camera that follows the lab boss round its corner, for `burst.ps1` |
| `cli_rootlag.luau` | client: how far the root moves between the gait's update and the frame being drawn |
| `srv_react.luau` / `cli_reactwatch.luau` | server fires hit reactions at the test body / client logs leg angles and foot drift |
| `srv_clip.luau` / `clipcheck.sh` / `cli_clipwatch.luau` | play clips on the test body; leg angles and standing-foot drift; one joint frame by frame |
| `body.sh LEGS` | a fresh test body with those legs in the Play session already running (~8 s) |
| `gaitrun.sh [prefix]` | drives the body through its gaits, measures its feet (~45 s), films the walk |
| `kicksheet.sh dir "Clip dur windup" ...` | plays clips client-side and tiles 20 frames of each |
| cli_reach.luau | how near the floor each arm, the legs and the body come in every clip of `_G.CLIPS`: a slam should land ON it |
| kofilm.sh + srv_ko.luau | films the test body being finished off (straight, heavy, upper, burn) |
| `ugkofilm.sh out bot\|mine [burn] [corner]` + `srv_ugko.luau` | finishes a fighter off in a real champion fight (KEEP_AI=true), filmed: how it lies ([UGKO]) and what the winner does ([UGWIN]) |
| `srv_ugapart.luau` | how far the other fighter stands from a downed one, and once it is up ([APART]) |
| cli_chains.luau | how tails, tentacles and wingtips trail in each clip: furthest bend, biggest turn in a frame, lowest point ([CHAIN]) |
| `kostill.sh` + `srv_kostill.luau` | how still a beaten body lies: its speed and its fastest piece every 0.4 s ([KOS]) |
| `chainfilm.sh` | one clip on the test body, close, from any side |
| `cli_chains.luau` | how tails, tentacles and wingtips trail in each clip: furthest bend, biggest turn in a frame, lowest point ([CHAIN]) |
| `reel.sh out-prefix "Clip dur windup" ...` | films a list of clips in ONE take and tiles it (much quicker than kicksheet) |
| `downsheet.sh prefix back\|front\|left\|right` | knocks it down, films the fall and the get-up |
| `cli_anktrace.luau` | one ankle frame by frame: height, toe height, foot pitch, knee bend |
| `srv_titan.luau` | server: a boss with no brain on the test floor (`_G.BOSS`, any of the four), named `LabBoss`; `_G.WALK` / `_G.WALK_SPEED` walk it round a square |
| `labfilm.sh prefix ms "client Luau"` | films it doing something set off on the client (24 frames; `m` = the boss) |
| `labdown.sh prefix back\|front\|left\|right` | floors it as a real fight would, films the fall and the get-up |
| `cli_deep.luau` | plays `_G.CLIPS` on `_G.BODY`: what goes under the floor in each, and when; the biggest jump in a frame (by the real outline of each piece) |
| `bossdeep.sh [BossId ...]` | every clip of all four bosses at once, against the floor (srv_labs + cli_bossdeep, [BD]); `ONLY=pattern`, `KEEP=1`: the copies are up already. Not the get-ups: `falls.sh` |
| `getupdeep.sh` | the five get-ups on the test body, against the floor |
| `lie.sh BossId ... mine` + `srv_lie.luau` | floors a body all four ways: how far over it is every 0.2 s and which get-up it is given ([LIE]) |
| `falls.sh BossId\|mine` | the same falls, measured through each get-up: biggest jump, what goes under the floor ([GU]). |
| `srv_enemyko.luau` | finishes one Training enemy of each kind: how it lies ([EKO]) |
| `clonelab.sh LEGS ...` | parks a copy of the test body on each kind of legs side by side (`Lab_<legs>`), to measure or film them together. `COPIES=7`: that many of each (8 at most), to share the clips of a sweep |
| `live.sh Gait FightAim ...` | is Play running the files on disk? Rojo's server can close or its plugin drop without a word, and every test after runs old code |
| `starts.sh` + `srv_starts.luau` | the body stands, or is let go of an idle habit, then walks off: how many of its first steps slid ([TURN]; `STARTS=16`, `ROWS=true` prints the frames; no KEEP_AI) |
| `footjumps.sh Clip seconds [R/L]` + `cli_footframes.luau` | the biggest one-frame move of a foot in a clip, on the floor and in the air |
| `tick.sh [Poison/Burn/Shock]` + `srv_tick.luau` + `cli_tick.luau` | how far each tick of a status rocks the player's Nightmare ([TICK]; a fresh Play, no KEEP_AI) |
| `ugchampion.sh 2..5 out-prefix` | a champion of the ladder fights the player's fighter: how many of its blows touch, and 40 frames of it (a fresh Play each; `SECS=32`) |
| `sweep.sh "^UG_" ...` + `cli_sweep.luau` | plays every clip matching those names on all the `Lab_` bodies at once: what goes under the floor ([SWEEP]). Every clip: `COPIES=7 clonelab.sh MangyHoundLegs JellyLegs`, then `sweep.sh ""` (~45 s). `HANDS=true`: how near the floor its arms come, too. Moulded leg and tail pieces by their real outline: `src/shared/PartOutlines.luau`, made by `hulls.pl build/knees/KneeMeshes.obj build/chain/ChainMeshes.obj` (`LEAST=` the limit, `HANDS=true` how near the fists come). Name real parts: `MangyHoundLegs`, `VenomousSpiderLegs`; a wrong name gives a two-legged body |
| `cli_kneedip.luau` | the lowest a shin goes in each of `_G.CLIPS`, and how that leg stood then ([KNEE]; `_G.ALL_LEGS`) |
| `cli_pawtrack.luau` | hip, knee and ankle heights of every leg through `_G.CLIP` on `_G.BODY` ([PAW]) |
| `cli_armlow.luau` | how near the floor the arms come on the hit of each of `_G.CLIPS`, the lean, the lowest leg piece ([ARM]). Compare this when a change lifts or tips the body |
| `cli_jump.luau` | the frames a body jumps in, through a clip ([JMP]) |
| `reelof.sh` / `reactfilm.sh` / `habitreel.sh` | film a named body doing a list of clips / taking a heavy blow of each kind / its idle habits |
| `cli_habitown.luau` | leaves the `Lab_` bodies alone for 45 s and counts the habits they start themselves ([HOWN]); start it when none is mid-habit |
| `srv_playfight.luau` | 40 s of real play: the companion fights Training enemies on its own AI ([PF]; KEEP_AI=true). With one enemy (`strings.sh`, `ONE=true strikegap.sh`), inside the pit's cage: across its fence blows fall short |
| `bosssnap.sh` + `cli_bosssnap.luau` | the biggest one-frame turn of wrists, heads, tails, arms and ankles in the boss clips that reach the floor ([SNAP]) |
| `cli_habitcut.luau` | an attack cutting off an idle habit: the biggest turn of a joint in one frame ([HCUT]) |
| `srv_habitstop.luau` + `cli_habitstop.luau` | the same for a real blow and a real order to walk ([HSTOP]; start the client one first) |
| `getupjump.sh BossId\|mine` + `cli_getuplag.luau` | sixteen falls, and the frames round any jump over 2 studs as it gets up, as drawn ([LAG]; mid-frame jumps, which nobody sees, in brackets), about 75 s |
| `cli_getup.luau` / `srv_yawdown.luau` | jumps and dips through a get-up / how far a body turns while it is down |
| `fightlist.sh BossId seconds Attack ...` | a real fight with just those attacks, and when each hit landed on the player and on their Nightmare (N); `STILL=true`, `PIN=1.5` (against the wall) |
| `slamlow.sh Right\|Left [Action] [Legs]` + `cli_slamlow.luau` | a real grab with a tentacle on that side: how near the floor it brings the enemy it holds ([SLAM]) |
| `srv_fight.luau` | server: a REAL encounter with `_G.BOSS`: every attack in turn on the player, when each hit lands against its clip, then kills it (`_G.KILL_IN` an attack, `_G.KILL_AIR` in mid-leap) |
| `cli_armtrace.luau` / `cli_shintrace.luau` / `cli_slamtrace.luau` | frame by frame round a hit, on the lab bodies: arms (`_G.PAWS=true`: feet) against the floor / leg pieces under it / the body's height through a slam ([AT] [SH] [ST]) |
| `hulls.pl` | makes `src/shared/PartOutlines.luau` from the forge's OBJ files; run it again when a part's model changes |
| `srv_stall.luau` / `srv_wallreach.luau` / `srv_whymiss.luau` | why a boss stopped attacking / how close to the arena's wall a body can stand / where the player stood at each of a boss's blows ([STALL] [WALL] [WHY]) |
| `burst.ps1` / `contact.ps1` | grab ~15 frames a second from one window / tile them into a contact sheet |

Call the scripts by a `C:/...` path (not `/c/...`): PowerShell reads the paths they hand it.

Window titles: `Build A Nightmare` (edit), `Server`, `Place1` (the client).
In Studio, the Gait module prints `[GAITDBG]` reports while a model's `GaitDebug` attribute
is a count above 0.
