# Awakened Ultimates Kit (Roblox Studio, Luau)

This kit adds playable awakened ultimates for **Eye Patch Kaneki** (Kakuja: red Centipede Kagune tendrils) and **Black Rabbit** (Yukoku: blazing wings and a golden energy beam).

- You don't need to animate anything by hand. A command-bar script builds every animation as real keyframes.
- It needs no uploaded assets.
- It works on R6 and R15 bodies.

**Controls**
- **G**: awaken
- **1 to 4**: ultimate moves (only while awakened)
- **F** (hold): block
- Pick your character with the panel in the top-left corner.

The hotbar and the awaken bar can also be clicked or tapped, so the kit works on mobile.

---

## Step-by-step placement

Copy each file's text into a new object with the **exact name** shown.

To create an object, right-click the parent in Explorer, choose **Insert Object**, then pick the type.

| # | Where in Explorer | Type | Exact name | File to paste |
|---|---|---|---|---|
| 1 | ReplicatedStorage | **Folder** | `AwakenedKit` | (folder only) |
| 2 | ReplicatedStorage › AwakenedKit | **ModuleScript** | `Config` | `ReplicatedStorage/AwakenedKit/Config.lua` |
| 3 | ReplicatedStorage › AwakenedKit | **ModuleScript** | `PosePlayer` | `ReplicatedStorage/AwakenedKit/PosePlayer.lua` |
| 4 | ReplicatedStorage › AwakenedKit | **ModuleScript** | `CameraFX` | `ReplicatedStorage/AwakenedKit/CameraFX.lua` |
| 5 | ReplicatedStorage › AwakenedKit | **ModuleScript** | `VFX` | `ReplicatedStorage/AwakenedKit/VFX.lua` |
| 6 | ReplicatedStorage › AwakenedKit | **ModuleScript** | `MoveVisuals` | `ReplicatedStorage/AwakenedKit/MoveVisuals.lua` |
| 7 | ServerScriptService | **ModuleScript** | `AwakenedCombat` | `ServerScriptService/AwakenedCombat.lua` |
| 8 | ServerScriptService | **ModuleScript** | `AwakenedGear` | `ServerScriptService/AwakenedGear.lua` |
| 9 | ServerScriptService | **Script** | `AwakenedServer` | `ServerScriptService/AwakenedServer.server.lua` |
| 10 | ServerScriptService | **Script** | `AwakenedDummies` | `ServerScriptService/AwakenedDummies.server.lua` |
| 11 | StarterPlayer › StarterPlayerScripts | **LocalScript** | `AwakenedClient` | `StarterPlayerScripts/AwakenedClient.client.lua` |

The result should look like this:

```
ReplicatedStorage
 ├─ AwakenedKit            (Folder)
 │   ├─ Config             (ModuleScript)
 │   ├─ PosePlayer         (ModuleScript)
 │   ├─ CameraFX           (ModuleScript)
 │   ├─ VFX                (ModuleScript)
 │   └─ MoveVisuals        (ModuleScript)
 └─ UltimateAnimations     (Folder, made by step 12)
ServerScriptService
 ├─ AwakenedCombat         (ModuleScript)
 ├─ AwakenedGear           (ModuleScript)
 ├─ AwakenedServer         (Script)
 └─ AwakenedDummies        (Script)
StarterPlayer
 └─ StarterPlayerScripts
     └─ AwakenedClient     (LocalScript)
```

**Step 12: build the animations (once).**
1. Make sure you are in Edit mode, not Play mode.
2. Open **View › Command Bar**.
3. Paste the whole of `CommandBar_BuildUltimateAnimations.lua` into it and press **Enter**.
4. The Output window should print `built 21 KeyframeSequences`.
5. `ReplicatedStorage › UltimateAnimations` now holds every animation. Save the place.

**Step 13: play.**
1. Press **Play**.
2. Pick a character in the top-left panel.
3. Walk to the three dummies in front of the spawn.
4. Press **G**, then **1 to 4**.

**If you installed the earlier CombatSystem scripts:** it also uses G and 1 to 4. Turn its scripts off before testing this kit: select `CombatMain`, `CombatDummies` and `CombatClient` and untick **Enabled** in Properties.

---

## The moves

Each move has its own shape and signature effect, so no two look alike.

| Key | Eye Patch Kaneki (Kakuja, blood red, organic) | Black Rabbit (Yukoku, gold crystal + lightning) |
|---|---|---|
| G | Camera zooms on the face, finger crack, then a snap zoom-out as the half mask and Centipede Kagune attach. Red veins crack across the ground. +20% speed. | Camera pans up the body; blazing wings and mask burst on with a lightning aura. +45% speed. |
| 1 | **Rampage**: hands plunge into the ground, the kagune burrows and erupts in a snaking line of 6 pillars (rock spikes plus a tendril bursting up), then both centipede tails crash down on the last one. Breaks block; black-and-white flash. | **Meteor Crystal Rain**: leaps 34 studs, draws a spinning crystal sigil in the sky, crystals fall in three closing rings, then one giant crystal drops in the centre. |
| 2 | **Kakuja Blitz**: three red blinks around the target (left, right, behind). Each leaves a crescent cut hanging in the air; Kaneki turns away and they all detonate, launching the target. | **Blazing Wing Dash**: a Z-shaped 3-step dash (3× a normal dash), lightning cracks at every corner, and the whole Z burns. |
| 3 | **Blood Roar**: deep inhale, then a forward cone of sound walls with the ground splitting in a fan (heavy hit), a weaker shove all around, and a 15% heal. | **Nova Burst**: a crystal shell grows around her, then shatters outward; spikes fire and lightning races along the ground in 8 directions. Breaks block. |
| 4 | **Calamity Execution** (cinematic): lunge grab and WeldConstraint, the kagune coil into a cocoon round the victim, spikes burst out on every stab, a twisting orbit camera, then a slam with a red pillar of light. | **Crimson Eclipse** (cinematic): dash through, freeze both, black eclipse in the sky, lightning crackling round the charging hand, a slow-motion twisting orbit, then a point-blank golden Yukoku beam. |

## How it feels like a Battlegrounds game

- **Anticipation and snap.** Every attack keyframe set has a slow wind-up eased in. The impact pose comes only 0.04 to 0.06 s later on Linear easing (the snap), followed by an overshoot and an eased settle. The server's damage timings in `Config.Moves` match those impact frames.
- **Camera.** The camera shake uses a trauma model with Perlin noise, so small hits wobble and big hits rattle. The FOV punches in on impact and springs back. There are zoom-outs on awakenings and dashes, and scripted cinematic cameras for the awakenings and both ult 4s.
- **Layered VFX.** Effects stack several layers:
  - neon shockwave rings in three colours and a ForceField dome
  - a white core flash
  - a scorched crater with glowing cracks that cool down
  - rocks that punch up and sink later
  - flying debris and lingering smoke
  - sparks and embers
  - a layered beam with a white core, gold middle and crimson edge, with rings travelling along it
- **The gear moves.** Kagune segments and wing feathers are chains of Motor6D joints that sway every frame.

## Tweaking

- **Numbers** (damage, cooldowns, radii, timings, colours, sounds): edit `Config`. Set `Config.TestMode = false` for real cooldowns; test mode cuts them to 25%.
- **Poses:** each keyframe is one line in the command-bar script. Change the numbers and run the script again.
- **Sounds:** the defaults are sounds built into Roblox (`rbxasset://sounds/...`). Put your own `rbxassetid://` ids in `Config.Sounds`.
- **Reduce flashing:** a player can turn off the black-and-white flash with `player:SetAttribute("ReduceFlashing", true)`.

## Honest notes

- These scripts have not been run in Roblox Studio yet; they were only checked with a structural checker. If anything errors, the Output window shows a `[AwakenedServer]`, `[MoveVisuals]`, `[VFX]` or `[PosePlayer]` message saying where.
- The animations play through `PosePlayer`, which reads the keyframes and drives the joints itself, so you never need to upload them.
