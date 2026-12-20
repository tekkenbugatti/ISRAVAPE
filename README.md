# ISRAVAPE

Client-sided Roblox Luau script that adds an "ISRAVAPE" Tool to your Backpack.

## Features

- The screen on the vape is a touch interface.
- Home screen: clock, date, battery, and app tiles: GAMES, MUSIC, STATS, ABOUT.
- GAMES: Tic Tac Toe (you vs the CPU), Snake, and Tap Challenge.
- STATS: your best Tap Challenge and Snake scores.
- ABOUT: ISRAVAPE art and "Made in Tel Aviv".
- MUSIC tile: turns the Hava Nagila loop on and off while the vape is equipped.
- Hold LMB (not on the screen): the vape moves smoothly to your mouth and plays the inhale sound.
- Release: the vape returns to your hand, exhales vapor, and plays the exhale sound.
- Longer pull: more and bigger smoke.
- The clock and date on the screen show your local system time.
- The model matches the ISRAVAPE picture: blue body, silver flag bands, screen, glass pod, black mouthpiece.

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
