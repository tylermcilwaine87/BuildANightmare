# Nightmare Animation Overhaul — Stage 1: Audit

Date: 2026-12-15. Scope: every animated Nightmare body in the game (player Nightmares in both
modes, the five Champion's Challenge AI fighters, the four bosses). The Handler (the player's
own avatar) is out of scope.

## 1. What a "Nightmare" is in this game (why the roster is not a list of creatures)

Player Nightmares are **built from parts**, so there is no fixed roster of creatures:

| Slot | Parts (AbilityId · AnimationSet) |
|---|---|
| Core | Wooden Body, Peeper Orb, Reinforced Core (ReinforcedGuard), Reactor Heart (EnergyOverload), Crystal Shell (CrystalBarrier), Obsidian Heart (MagmaShell) |
| Head | Cracked Skull (Bite, jaw), Electric Jaw (ChargedBite, jaw), Frost Horns (FrostRam), Scrap Visor (ScrapVisorBeam), Dragon Skull (DragonBreath, jaw) |
| Arms ×2 | Rusty Claw (RustySlash · Claw), Shadow Tentacle (TentacleLash · Tentacle), Demonic Claws (DemonRend · Claw), Magnetic Claw (MagnetPull · Claw), Titan Hammer Arm (HammerSlam · Hammer), Inferno Gauntlet (MeteorFist · Hammer) |
| Legs (= body plan) | **Biped**: Jelly Legs, Phantom Legs, Scrap Legs · **Quadruped**: Mangy Hound Legs, Venomous Spider Legs · **Floating**: Drifting Wisp |
| Back | Tiny Bat Wings (BatDive), Void Wings (BlinkDash), Phoenix Wings (PhoenixDive) |
| Tail | Bent Metal Tail (TailSweep), Scorpion Tail (VenomSting) |

The rig is shared per body plan (`NightmareAssembler`): `Joint_Core`, `Joint_Head`
(+ `Sub_Head_Jaw`), `Joint_RightArm/LeftArm` (+ `Sub_*_Fore` elbow), `Joint_Legs` +
`Sub_Legs_L/R` (biped) or `Sub_Legs_FL/FR/BL/BR` (quadruped), `Knee_L/R`, `Sub_Back_L/R`,
`Joint_Tail`. Arms are optional (armless builds exist). So the animation "roster" is:

* **3 body plans** × **arm sets** (Claw / Tentacle / Hammer / none) × **head** (jaw or no jaw)
  × optional wings / tail — every combination must look right.
* **4 bosses**, each with its own hand-built rig: Scrap Titan, Mirror Warden, Storm Beast,
  Abyssal Maw.
* **5 AI champions** (UGChallengeService) — these are part-built Nightmares, so they inherit
  whatever the body plans get.

## 2. How animation works today

* `NightmareAnimator` (client) writes `Motor6D.Transform` every frame. Layers, in order:
  procedural base (idle, walk) → boss motion (`BossMotion`) → fight stance / footwork
  (`RingCraft`) → guard → keyframed clip (`NightmarePoses` / `BossPoses`) → fade → hit
  reaction.
* Keyframed clips are **real keyframe data** (per-joint keys, easing, `Hit`/`Step`/`Whoosh`
  markers), played at the speed that puts the `Hit` marker on the server's impact time.
  `tools/AnimationExporter` exports them to editable KeyframeSequences (`src/shared/Animations/*.rbxm`).
* `FightAim` bends the striking arm onto the real target during a clip; this only works on
  code-played clips. A published AnimationTrack would skip it.
* `RagdollService` (server) does physical knockdowns with anatomical joint limits, then a
  get-up clip.

## 3. Coverage today

### Player Nightmares

| Category | Biped | Quadruped | Floating | Verdict |
|---|---|---|---|---|
| Idle | sine breathing + head drift + arm sway; `IdleLook` glance | same | bob + wobble | **Generic.** No personality by parts, no weight difference, no eye/jaw life |
| Walk / run | one sine stride for every speed; hips only, **knees never bend**, **no foot planting (feet slide)** | diagonal trot only, no gallop | — | **Weak.** No run/sprint distinction, no acceleration/stop, no lean into turns |
| Sprint, turn, jump, land, fall | none | none | none | **Missing** |
| Strafe / backwards | footwork in fight stance only (RingCraft) | partial | partial | Partial |
| Dodge / slip | UG slips (Biped) | reuses biped | reuses biped | Partial |
| Combat stance / guard | yes | yes | yes | OK |
| Light / heavy strikes | UG set: Jab, Cross, Lead Hook, Uppercut, Liver Hook, Overhand, Launcher, Body Blast, Spinning Backfist, Double Slam, Feint; Heavy | **reuses Rage/Beast clips** | reuses biped | Biped OK; others thin |
| Kicks | **none** (kicks exist only for the Handler) | n/a | n/a | **Missing** for biped legs |
| Combos | Brutal Boxer, Perfect Counter, Savage Execution, Cyclone Destroyer, Ground Breaker, Aerial Crusher, Titan Combination, + Steel Breaker / Cyclone Crusher / Titan Impact (UG) | Predator Rush (I/II), Beastly Assault, Predator Counter | Common only | OK on biped |
| Grapples / throws | only inside abilities (Clamp, Wrap, Pin) | same | same | **Missing as moves.** Clinch on a possessed opponent is blocked (server ownership) |
| Abilities (20) | **every ability has its own clip** (`Ability_<Id>`) with a Hit marker | quadruped variants via `forQuadruped` | shares biped | **Present, needs per-body audit** (section 4) |
| Hit reactions | 8 keyframed (Jab, Cross, HookL/R, Upper, Body, Leg, Heavy, Block) + procedural flinch | **procedural flinch only** | **procedural flinch only** | Biped only |
| Knockdown / get-up | ragdoll + `GetUp` (one clip for all) | same clip | same clip | **Generic** |
| KO / defeat | procedural collapse | same | same | **Generic** |
| Victory / entrance | 12 UG clips (biped + quadruped versions) | yes | yes | OK |
| Secondary motion | tail: one sine; wings: sine flap; tentacle arm: one elbow joint, **no chain**; jaw only in clips | same | same | **Weak** |

### Bosses

| Boss | Idle / move | Attack clips | Hit react / KO / defeat |
|---|---|---|---|
| Scrap Titan | BossMotion (own stride with footfalls) | Swipe, Barrage, MagnetPull, Roar, WreckingCombo, MagnetUppercut, ScrapQuake, ReactorRush, Slam (9) | procedural flinch + "broken" sag; no own falls |
| Mirror Warden | BossMotion (floating knight) | Combo1-3, Slam, Barrage, ShatterNova, Roar, PrismBeam, MirroredStrike, ShardLance, ShieldRiposte, Kaleidoscope (12) | same |
| Storm Beast | BossMotion | ThunderPounce, ChainLightning, Thunderstorm, Swipe, StaticNova, ThunderMaul, StormCharge, RollingThunder, SkySplitter (9) | same |
| Abyssal Maw | BossMotion (idle only, ignores speed) | Burrow, Erupt, TentacleSlam, Inhale, InkSpit, AbyssPools, Roar, AbyssalLash, Devour, Undertow, InkTide (11) | same |

## 4. Ability → animation map (to be checked body by body in Stage 3)

Every ability already routes to `Ability_<Id>` and its damage is timed to the clip's `Hit`
marker. What still needs checking for each ability on each body plan: does the right limb
move (left arm vs right arm, armless builds), does the jaw open on bites, does the tentacle
chain wrap, and is there a fallback anywhere that plays a generic swing.

| Ability | Part | Shape | Must show |
|---|---|---|---|
| Bite / Charged Bite | Cracked Skull / Electric Jaw | Melee, Clamp | jaw opens, head drives in, clamps, shakes, rips away |
| Frost Ram | Frost Horns | Charge | head drops, legs load, sprint, horns first |
| Visor Glare | Scrap Visor | Glare | head locks on, braces, beam ticks |
| Dragon Breath | Dragon Skull | Breath | inhale (chest/jaw), jaw wide, head sweeps the cone |
| Rusty Slash / Demon Rend | Claw arms | Melee, Sweep | claw raised, body rotates, swing through, follow-through |
| Tentacle Lash | Shadow Tentacle | Melee, Wrap | tentacle extends, wraps, hoists, slams, releases |
| Magnet Pull | Magnetic Claw | Pull | arm braced out, body leaning back, hauling |
| Hammer Slam / Meteor Fist | Hammer / Gauntlet | AoE / Leap | crouch, arms up, leap or drop, impact, recoil |
| Bat / Phoenix Dive, Blink Dash | Wings | Charge | wings beat, body launches, dive line |
| Tail Sweep / Venom Sting | Tails | AoE / Melee, Pin | tail loads behind, whips round / strikes and holds |
| Reinforced Guard, Crystal Barrier, Magma Shell | Cores | Shield | brace and harden |
| Energy Overload | Reactor Heart | AoE | core charges, body arches, release |

## 5. Biggest gaps, in order

1. **Locomotion** is a sine wave: no foot planting, no knees, one cycle for every speed, no
   jump / land / fall / turn / sprint / stop. This is the single most visible weakness.
2. **Quadruped and Floating bodies** have no hit reactions and borrow biped strikes.
3. **Secondary motion**: tentacles, tails and wings are single sine joints.
4. **No Nightmare kicks**, and no grapples outside abilities.
5. **Knockdowns, KOs and defeats** use one generic clip / collapse for every body and boss.
6. **Idle** has no personality by part (a Titan Hammer biped idles like a Jelly Legs one).
   *Done 2026-12-23: 28 keyed habits, one per part (`IdlePoses`), played every 5 to 11 s over the breathing.*
7. Bosses have strong attack sets but **no own hit, fall, get-up or death animation**.

## 6. Constraints that decide how this gets built

* **Any part combination** must animate, so clips are per body plan + per arm set, keyed by
  joint names, not per creature. Bosses get their own libraries (bosses are unique).
* **Publishing animation assets** (getting Roblox asset IDs) has to be done from Studio
  under the owner's account. I author the clips as keyframe data and export them as
  KeyframeSequences you can open in the Animation Editor; I do not publish them.
* **FightAim** (arms reaching the real target) only works on clips played by our animator.
  Moving to published AnimationTracks would need FightAim rebuilt as a post-track IK layer
  first, or punches stop connecting.
* Every change must be proven in a Studio Play session with frames and measurements
  (never in edit mode: Team Create).
