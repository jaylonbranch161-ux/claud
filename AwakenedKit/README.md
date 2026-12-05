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

| Key | Eye Patch Kaneki (Kakuja) | Black Rabbit (Yukoku) |
|---|---|---|
| G | Camera zooms on the face. Finger crack. Snap zoom-out as the half mask and Centipede Kagune attach (Motor6D on your own avatar). +20% speed. | Camera pans up the body. Blazing wings and mask burst on. +45% speed. |
| 1 | **Rampage**: 8 tendrils erupt from the ground, pull everyone in, then slam (crater, breaks block, B/W flash). | **Meteor Crystal Rain**: launches 34 studs up and rains 18 exploding crystals over a 26-stud area. |
| 2 | **Kakuja Blitz**: red-blur teleport behind the nearest enemy, 3 tendril slashes, then an uppercut launch. | **Blazing Wing Dash**: 3× dash distance and a burning trail that hurts anyone who touches it. |
| 3 | **Blood Roar**: inhale, then a roar shockwave that knocks everyone back and heals 15% HP. | **Nova Burst**: charge, then a crystal-spike explosion that breaks block and knocks back. |
| 4 | **Calamity Execution** (cinematic): lunge grab, WeldConstraint both players together, 4 s kagune barrage, slam (crater and B/W flash). | **Crimson Eclipse** (cinematic): dash through the enemy, freeze both, black eclipse in the sky, slow-motion orbit, then a point-blank golden Yukoku beam (final explosion and B/W flash). |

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
