# ISRAVAPE

Client-sided Roblox Luau script that adds an "ISRAVAPE" Tool to your Backpack.

## Features

- Hold LMB: the vape moves smoothly to your mouth and plays the inhale sound.
- Release: speed boost, jump boost, one double jump, slow fall, pulsing cyan highlight, speed trail, body aura, FOV kick, cyan screen tint, exhale vapor and sound.
- Longer pull: stronger and longer boost, and more and bigger smoke.
- All boost effects fade away slowly when the boost ends. Then a 4 second cooldown blocks the next pull.
- Vape tricks: a short pull (under 0.55 s) blows a smoke ring, a medium pull (0.55 s to 2 s) does a ghost inhale, and a long pull (2 s or more) does a French inhale.
- Trick combo: do smoke ring, then ghost inhale, then French inhale within 20 seconds. The combo gives +20% speed, +3 seconds of boost, and a vapor burst. A message on your screen shows the trick name and the combo step.
- Hold for about 15 seconds: damage and cough.
- The clock and date on the screen show your local system time.
- The model matches the ISRAVAPE picture: blue body, silver flag bands, screen, glass pod, black mouthpiece.
- Hava Nagila plays in a loop while the vape is equipped. It stops when you unequip it. Only you hear it.

## Usage

Option A: paste the code from `VapeClient.lua` into your executor and run it.

Option B (loadstring):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tekkenbugatti/ISRAVAPE/main/VapeClient.lua"))()
```

Or run the loader file:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tekkenbugatti/ISRAVAPE/main/VapeLoader.lua"))()
```

## Notes

- `loadstring` and `game:HttpGet` work only in executors, not in normal Roblox scripts.
- Running the script again removes the old copy first.
