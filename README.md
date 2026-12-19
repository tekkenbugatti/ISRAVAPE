# Vape Client (ISRAVAPE)

Client-sided Roblox Luau script that adds an "ISRAVAPE" Tool to your Backpack.

## Features

- Hold LMB: the vape moves smoothly to your mouth and plays the inhale sound.
- Release: speed boost, jump boost, one double jump, slow fall, pulsing cyan highlight, speed trail, body aura, FOV kick, cyan screen tint, exhale vapor and sound.
- Longer pull: stronger and longer boost, and more and bigger smoke.
- All boost effects fade away slowly when the boost ends. Then a 4 second cooldown blocks the next pull.
- Hold for about 15 seconds: damage and cough.
- The clock and date on the screen show your local system time.
- The model matches the ISRAVAPE picture: blue body, silver flag bands, screen, glass pod, black mouthpiece.
- Hava Nagila plays in a loop while the vape is equipped. It stops when you unequip it. Only you hear it.

## Usage

Option A: paste the code from `VapeClient.lua` into your executor and run it.

Option B (loadstring):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tekkenbugatti/vape-client/main/VapeClient.lua"))()
```

Or run the loader file:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/tekkenbugatti/vape-client/main/VapeLoader.lua"))()
```

## Notes

- `loadstring` and `game:HttpGet` work only in executors, not in normal Roblox scripts.
- Running the script again removes the old copy first.
