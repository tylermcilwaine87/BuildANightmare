# Animation overhaul: report (2026-12-23)

## Asset IDs: there are none
Every Nightmare and boss animation runs from **keyframes stored in the code** (`NightmarePoses`, `IdlePoses`,
`TitanPoses`, `WardenPoses`, `BeastPoses`, `MawPoses`), played by `NightmareAnimator`. They are keyed clips, with
legs, tails and limp bodies solved live on top. **None of them is a published Roblox animation**: publishing needs
the owner's own upload in Studio, and that has not been done.

- The game does not need them: with no id it plays the keyframes, in Studio and live.
- `src/shared/Animations/*.rbxm` were exported on 15 December and are **stale**. Export again
  (`tools/AnimationExporter.luau`) before uploading any.
- Exported Titan and Storm Beast clips have few or no leg keys, because the gait solves their legs.
- `Config.Dev.PreviewKeyframesInStudio` is off.

## What is solved live, not animated
Walking, running, turning, stopping, jumping and landing (`Gait`); how tails, tentacles and wingtips trail
(`Chains`); reaching a target, landing on the floor and staying out of it (`FightAim`); limp bodies
(`RagdollService`).

## Done
| Area | State |
|---|---|
| Movement | feet plant and step on every body plan; knees and ankles on the sculpted legs |
| Abilities | 22 measured on two legs, jelly, hound, spider and phantom legs; slams reach the floor |
| Strikes, combos, ultimates, intros, victories | 82 clips on 5 kinds of legs against the floor; the eight ultimates filmed on all five (Void Collapse without its effects, which come from a real cast) |
| Hit reactions | by where the blow lands, on two and four legs and on each boss |
| Knockdowns, get-ups, defeats | every body goes all the way down and gets up off what it landed on |
| Idle | a habit for each of the 28 parts, all filmed; left alone for 45 s, bodies started 4 to 8 by themselves (two legs, phantom, hound with their feet still; spider and wisp counted only). Dropped cleanly for an attack, a blow and walking off |
| Bosses | own movement, attacks, reactions, falls, get-ups and deaths |
| Underground | champions fight with the same clips; throws, knockouts and victories |

## Tested in real play
A hound, a two-legged and a spider companion fought Training enemies for 40 s each on their own AI: 229 hits, 11
enemies beaten, 4 knockdowns taken and got up from, no script errors. Underground champion fights were run with a
real throw and real knockouts. Heavy Throw (2026-12-24): a guard raised inside the parry window stops a jab but not the
throw, as designed; a slip beats it. Thrown by two legs and by a hound, the victim was carried at one height for all, up
to 1.1 and 2.7 studs above the hands: it is now carried as high as the thrower's hands go, out round its face, and the
hands stay on it (0 to 0.5). The same for the companion's grab slam. All four bosses were run through real encounters earlier in the work.

## Known and not fixed
- Feet slipping in turns (fixed 2026-12-24). A body made to do nothing but turn (small circles, square corners, straight
  back the way it came; `turns.sh`): steps that moved more than 0.1 studs were 23 of 173 on the two scrap legs, worst
  1.15; now 0 of 118, phantom 0 of 106, spider 0 of 333, hound 2 of 489, jelly 2 of 138 (those two before the last
  part of the fix). Walking, running and sprinting straight on scrap legs: 0. Four causes: a foot lost its twist in one frame as
  it lifted; it pivoted and rolled about its ankle, not its sole; a leg at full stretch dragged its foot; and a body the
  server moves arrives in jumps of up to 1.2 studs, its feet with it (it is now drawn gliding through them, up to 1.2
  behind for a moment, 0.02 at a usual blow). The simulation never showed it: it measured the ankle, not the sole. It
  does now: slips summed over its 343 rows 620 before, 72 after, no row worse. The hound's first step after a fresh
  start once slid 0.8: see the next line.
- Feet slipping on the first steps from standing (fixed 2026-12-24; `starts.sh`: stand, or let go of an idle habit, then
  walk off). On two legs 3 to 5 of about 100 steps slid, the worst 4.7 studs and through the floor. The blend out of the
  habit pulled a foot that was already stepping back into its standing pose; and a foot could be put most of the way
  through its first step in one frame (spider 4 of 213, worst 0.48). Now two legs 0 of 63 and 0 of 67, hound 0 of 277,
  spider 0 of 215; jelly 0 of 85 and phantom 0 of 65 with the first cause fixed only. The price, in the simulation: two rows
  of the hound sprinting are worse (one from 0% to 5% of steps), the total 72 before, 77 after. Live, sprinting: 0 of 102.
  Turning on the way, the live hound still slid in 5% of steps, worst 0.18: fixed, see the next line.
- The last small slides (fixed 2026-12-25). A foot's ankle was not allowed to bend as far as a low, folded leg needs, so its
  sole was dragged. Live, on the final code: hound turning 0 of 736 and 0 of 740, setting off 1 of 274 (worst 0.17); spider 0 of
  332, jelly 0 of 141 and 0 of 78, phantom 0 of 114 and 0 of 65, scrap legs 0 of 114 (turning; setting off only for hound, jelly and
  phantom); Storm Beast 0 of 163 (59 of 395 before), its body at most 0.35 in a frame (0.96 to 1.5); Scrap Titan 0 of 74.
  In the simulation, slips summed over 343 rows: 71 before, 17 after, all in the spider circling fast (live: none). One
  Beast corner at full speed still jolts 0.88 there; not seen live.
- Blows landing before the fist did (fixed 2026-12-24). Each landed blow holds the striker's clip still for 0.04 to 0.075 s,
  and that was never made up: by the fifth punch of a string the server's blow came with the fist still wound up. Measured
  in real fights against one enemy (`strikegap.sh`, a blow touches under 0.3 studs): Brutal Boxer II thrown over and over
  40 of 54 before, its finisher 0 of 5; after 45 of 49 and 4 of 6. Free fights: 48 of 57 before, 50 of 56 after.
- Strings that were never aimed (fixed 2026-12-24; `strings.sh`, each thrown over and over at one enemy, touches of blows
  landed). Before and after: Ground Breaker's low kick and knee 1 of 10, then 9 of 9; Aerial Crusher's flying knee and spike
  0 of 6, then 36 of 40; the rolling charge 1 of 8, then 48 of 55 (its leap ended 0.2 s after its first blow); the
  hound's biting strings, headbutt and tail whip together 12 of 36, then 0.8 to 1.0 of each but these: headbutt 11 of 14,
  Beast Pounce 14 of 25 (its last tear, as it hops off, 2 of 6) and Predator Rush's last slam 1 of 2 (too few to say).
  The headbutt's lunge may now carry it 6 studs, 3 before, so it lands on enemies it used to stop short of. The test had
  skipped blows without a named reaction (finishers, the pounce, the roll); it counts them now, but not wide shockwaves.
  Then all five bodies. Two more causes: the aim guessed how far a head or paw reaches (now taken from its pose), and
  a leap reached them on screen about 0.1 s after its blow (now it gets there 0.08 s before). The spider's Predator Rush went
  from 4 of 13 to 13 of 17 and its roll is 17 of 17. Last runs, all strings: scrap 74 of 76, hound 56 of 71 (Predator
  Counter alone 44 of 51), spider's leaping strings 63 of 83; before those two changes jelly 92 of 97 and phantom 76 of 90
  (run again below). Weakest: the spider's headbutt, 2 of 4. Beast Pounce was as weak (hound: landing bite
  15 of 18, the two shakes 10 of 23) because its own landing knocked them 6 to 9 studs off. It now pins them for the maul
  and floors them as it tears loose, and every leap aims ahead of somebody on the move: hound 50 of 53 (before the
  aiming ahead; 19 of 20 after), spider 37 of 43. Ordinary step-ins had the leaps' fault: they arrived with the blow, which a player
  sees a tenth of a second before the body. They now arrive 0.08 s early, and go to where somebody sliding back will be:
  phantom 44 of 59 to 73 of 77 (its uppercuts 6 of 11 to 15 of 15; 46 of 52 in another run). The measure itself then
  proved too harsh: it took the nearest point once, from a part's middle, and read tilted boxes that touch as up to half
  a stud apart. Every contact figure above this line was read that way, so those misses are overstated. Corrected, and with
  heads pushed in 0.3 further: hound pounce 30 of 30, headbutt 8 of 10 (19 of 26 before the push); two legs 55 of 61,
  the Aerial Crusher's launcher 10 of 12 and spike 6 of 9; over a longer run 19 of 23 and 15 of 17, its knee 16 of 18. A boss can't be pinned: the later blows of a clinch step in to it, the knee clinch touching a Scrap Titan 34 of 36; five
  ordinary strings thrown at it, 100 of 102.
  What still misses is mostly an enemy already further off than the 2.4 studs a body may lean in.
- The Underground's strikes (fixed 2026-12-24; `ugstrikes.sh`, the player's fighter against a winded champion 7 studs off,
  who stands still). Never aimed before: on two legs the launcher, spinning backfist and two-handed slam touched 0 of 6,
  now 12 of 12 with the body blast; on the hound the rear-up and crash-down 0 of 10, now 11 of 11, and the tail whip 0 of 2,
  now 9 of 9. The jab, cross, hooks, uppercut, overhand and roundhouse already touched, 20 of 20. Filmed side on, two legs.
- The ring's bite played at 29% of its speed, its jaws shutting a second after the damage, and the claw rake at 74% (fixed
  2026-12-24): both borrow an ability's clip, which is timed by its own "Hit" frame. Now timed by it (`ClipHit`) and aimed:
  bite 0 of 6, then 8 of 8; rake 0 of 1, then 10 of 10; shock jab, lunging strike and charged finisher 8 of 8 as they were.
  The companion's own bite is as it was: the aim added nothing to it in six casts (`srv_bitecast.luau`, filmed).
  The player's fighter built from each other champion's parts, every plain strike twice: Rustbucket Rex 16 of 16, the Grave
  Baron 18 of 18, Ironjaw 17 of 17, Mother Mandible 14 of 18, now 19 of 20 (the last 0.38 short): her forepaws stopped 0.25
  to 0.36 short and go 0.3 deeper, and the test had counted some ticks of her poison as blows. A hound's strings after it: 42 of 48. The body blast never landed straight after a launcher, the champion getting up; alone it did, 3 of 3.
  Against a champion on the move (two legs, 2026-12-24): walking in 8 of 8, circling 16 of 16; backing off at 14 studs a second
  from 7 studs, with the player's fighter standing still, only the jab lands (2 of 2 touching) and the rest miss outright.
  With a real tentacle: drag-in 7 of 8 (the other 0.38 short), the bite after it 8 of 8.
  The champions themselves, each fighting the player's fighter for half a minute, their blows that landed (`ugchampion.sh`; a Studio-only
  switch opens the ladder, nothing is saved): Rustbucket Rex 30 of 30, Mother Mandible 30 of 30, the Grave Baron 22 of 22,
  Ironjaw 26 of 26 touching. Filmed: footwork, knockdowns, backing off while it gets up.
- All five bodies after every change above: jelly 77 of 80, phantom 72 of 87. The phantom's Aerial Crusher is its weakest, its
  launcher 11 of 25: it floats higher, and the fist mostly passes 0.3 to 0.6 over a short enemy. Left as it is.
- The Scrap Titan no longer slips on corners: 0 of 22 steps, worst 0.02 (10 of 28, worst 0.54). It turned at 600 degrees
  a second; each boss now has its own turning speed (`TurnRate`), and a boss squaring up to strike is drawn coming round
  instead of snapping. The Storm Beast slid a little still, 18 of 124 steps over 0.1 (74 of 137, worst 1.07): fixed since.
- The Storm Beast's body no longer jolts in corners (fixed 2026-12-24; `corners.sh` prints the body's height now). It jumped up to
  4.2 studs in one frame, down to 2.4 over the floor: a paw came down where the body had been heading before it turned, out
  of its leg's reach, and the body was hauled down to it. It stays up till its leg can reach, and a boss's step can no longer
  be finished in one frame. Now 0.96 at most and never under 5.36 (two runs). One paw had also jumped 1.8 along the
  floor; the worst is now 0.23. It still slid that little in 59 of 395 steps: fixed since.
- The spinning back kick's standing foot stays on its spot (fixed 2026-12-24): it jumped 0.41 in one frame, twice a kick,
  and now moves 0.04 at most in a frame (three kicks). It turns round on its sole with the body. The knee clinch, roundhouse and Perfect
  Counter: 0.02 at most. The earlier figures here (0.11 to 0.14, 0.04 to 0.12) came from a script that left out the knee
  and ankle; `footjumps.sh` follows both now. Measured on two legs only.
- Every clip against the floor on the hound, the jelly and the spider (2026-12-24; pieces measured a little large). Fixed:
  a hound's front legs folded flat under it while its back ones stood at full stretch, so its shins went 0.3 to 0.5 in
  and, in Thousand Eye Glare, its front paws hung in the air through the beam. Fixed: the hound never came down onto its
  fist in its ground slams (its own copies of those clips had lost their mark). Left, standing: about 30 of the hound's
  144 clips have a shin 0.25 to 0.4 in for a moment, and up to 0.5 on the hit of a two-fisted slam (Bastion Quake, Scrap
  Apocalypse), where the fists on the floor were put first; its tail 0.4 in Void Collapse; the jelly shin under 0.3.
  Better since (2026-12-25), and measured by the real outline of the moulded pieces (`hulls.luau`), not a guess: 4 standing clips
  over 0.25 left (Scrap Apocalypse 0.33, Crystal Cataclysm 0.31, both Meteor Fists 0.26), for a frame or two on the hit; the jelly
  0.26 at most. The tail is kept off the floor after its whip is laid on, and is clean. The hound's hammer slam now stops 0.25 over
  the floor (0.1 before), its other fists as they were.
- Ground slams: the fists come to the floor on the hound and within 0.2 to 0.5 on two legs. The spider's stopped a full
  stud over it; now 0 to 0.5, and 0.7 in Crystal Cataclysm: its legs fold no further.
- Getting up (2026-12-24, real falls): the hound and the Beast clean, the Titan as before (a tire 0.6, a foot 0.55 for a
  moment). A two-legged crate rolling off its side went 0.88 in, now 0.5 at most (measured as a full box, so an upper
  bound). The hound's head no longer goes in getting up off its back; it never landed on its back in the falls measured,
  and played on a standing body that clip still had its thighs 0.7 in.
  Since (2026-12-25) the body comes up for a knee folded under it: those thighs are clear (a claw 0.39 for a moment), the other
  get-ups 0.32 at most on hound, jelly, phantom and scrap legs (0.45 before). 48 real falls of the hound: nothing jumps on
  screen. `falls.sh` can show a jump of 3 to 5 studs at 0.2 s: it reads mid-frame, before old places from the network are
  put right; `getupjump.sh mine` shows both.
- A blow no longer lands from across the room (fixed 2026-12-25). Held up on its way in (by the training pit's fence, in the tests)
  while the enemy walked off, the companion's blows still hurt it 5 to 6 studs away, 3 of 111. Beyond its longest limb and a
  stride (3 studs) a companion's blow now misses. Not for bosses as targets, shockwaves, or a player's own blows. In
  the open: 59 of 61 blows touch, worst 0.37.
- A body can come to rest with Roblox saying it stands on nothing (seen twice, by chance, among some thirty parked hounds). Its arms, tail
  and get-up then went up to 1.1 through the floor. The floor is now looked for: clean on one body caught like that and
  on one made so.
- Poison and fire no longer act as punches (fixed 2026-12-24; `tick.sh`). Each tick rocked the body back (the head 5 to 7
  degrees, more with the stance moving), froze the one who had poisoned it for 0.04 s in the middle of its own strike, played the
  punch sound and, in the ring, added to the hit combo. Now a tick shows its number and flash only: standing in its stance
  the head moves 0.4 to 1.6 degrees, which is the stance. A shock still jolts. Sound, combo count and freeze were
  changed in the code but not measured.
- Boss clips against the floor, all 53 of the four bosses, breaks and deaths included (fixed 2026-12-23: feet were up to
  1.4 under, the Warden's blade 1.3, the Maw's tentacles 2.3 and its jaws 8 while it lay broken or dead). Left: the
  corners of the Titan's shins 0.4 to 0.65 in a crouch, its feet up to 0.7 and the Beast's claws 0.5 for a few frames.
  Since (2026-12-25; its shins are a little slimmer and it stoops with its feet): every attack of both clean but Thunder Maul, a shin
  0.33 for 0.05 s. Left: the Titan's knee 0.36 while broken, its feet 0.35 to 0.5 for a frame or three dying and recovering, the
  Beast's claws 0.6 for two frames dying.
  On purpose: the Maw's face driven into the ground (Abyss Pools, Ink Tide) and its Burrow, and the Warden hanging
  off its planted blade when broken.
- The tentacle slam's arm stops 0.7 to 0.8 above the floor because an enemy is in it: thrown for real, the enemy is
  carried up to 7 studs and let go 0.7 above the floor, thrown down (both sides; jelly and hound on the left). The
  companion never threw it with a tentacle on the left arm only; it does now.
- Boss attacks that seemed to miss were traced (2026-12-23). Kaleidoscope and Thunder Maul had been aimed at the
  Nightmare, which the test did not watch; Thunderstorm scatters its bolts on purpose. Storm Charge and Reactor Rush had
  a real gap: their hit ended where the boss's middle stops, 3 studs inside the arena's radius, so anyone against the
  wall was safe. It now reaches the boss's front: 4 of 4 (Titan) and 5 of 5 (Beast) landed on a body at the wall.

## Not tested
- The Abyssal Maw's open phase was filmed once in a real fight (2026-12-23): Abyss Pools, Ink Tide and Devour landed.
- Getting up, a floored Mirror Warden was sometimes thrown 4 to 7 studs for five frames (8 of 36 falls): its old, lying
  places arrived after it had been stood up. Held upright on each client now: 0 of 32 as drawn. The Titan, the Beast and
  the player's body never showed it in the falls measured, and it was not tested over a live network.
- Two real players in an Underground round, and matchmaking across live servers.

## Before publishing the game
- 36 monetization ids are still 0, so nothing can be bought.
- The Robux button has not been clicked through to a real prompt.
- Re-export the clips if any are to be uploaded; they are not needed to play.
