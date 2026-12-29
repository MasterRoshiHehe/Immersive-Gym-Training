# Immersive Gym Training

In the story mode of **Leonida**, every exercise now trains its own muscles. Squats build thighs and butt, bench press builds the chest,
and what nobody trains slowly fades. It shapes the body of Lucia and Jason, each with their own progress.

> **This is vibecoded.** All of the code was written by Claude (Anthropic's AI). MasterRoshiHehe decided what it should do
> and tried it in the game. No human has reviewed it line by line.

> **Not affiliated with the rightful copyright owners.** Unofficial, free fan project. The names and content of Leonida belong
> to their owners, who reserve all rights to them. No game files are included. Offline story mode only.

## What it does

- Twelve muscles: thighs, butt, calves, chest, shoulders, biceps, triceps, forearms, back, neck, abs and obliques.
- It hears which exercise the game's gym reports, for example squats, leg press, deadlift, bench press, pull-ups, dips, curls, treadmill and bike.
- The game's own four strength levels stay as they are. At level 4 she is in shape. After that, every set takes the trained muscles further, in looks only.
- A muscle nobody trains rests for 3 game days and then fades over 30, but not below in shape once it has been there.
- Climbing and fighting add a tiny bit, with a low limit per day.
- With RaceMenu there is a page with a bar for each muscle, on the **Workout** tab.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | played on **1.2.1** |
| [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies), with its workout body switched on | **1.5.3-r78** |
| Optional, for the page with the bars: [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port) | **0.22.5** |

**Take More Jacked out first.** Both listen at the same place in the game, so they can't run together.

## Install

1. Close the game and back up your save.
2. Install Immersive Bodies.
3. Download the zip from this page's **Releases** and copy its `plugins` and `scripts` folders into your VISE folder (the folder with `vise_core.dll` in it).

To remove it, delete `plugins\gym_training.asi` and `scripts\gym_training.luau`. The body then follows the game's strength level again.

To switch it off for a while, use its page in RaceMenu, or set `"on": false` in `scripts\.data\gym_training.json`.

## Good to know

- **State:** it loads and hears the exercises in game, and a counted set was seen in an earlier version with five muscle groups. The twelve muscles
  and the gains from climbing and fighting are not confirmed yet.
- Exercises it has not met yet have guessed names: home gym, punching bag, tyre flip and sit-ups. If one doesn't count, `vise.log` says
  `gym training: exercise ... is not known yet`. Please open an issue with that line.
- Going back to an older Immersive Bodies than r78 needs a backup of `mods\body_studio\workout_progress.json` and `workout_progress_jason.json`.

## For other mods

Your mod can add tiny gains too. They share the same daily limit:

```lua
vise.events.emit("training.small", {
    source = "my mod",
    who = "lucia",                             -- or "jason"
    muscles = { thighs = 0.02, calves = 0.03 }, -- in shares of one good gym set
    cardio = false,
})
```

## Build and tests

`src/gym_training.cpp` is one file. Build it as a 64-bit DLL with C++20 and VISE's `sdk/include`, and name it `gym_training.asi`.
`tests/gym_training.test.luau` runs in VISE's own mod tester (`vise-mod-test`).

## Settings for mods by others

The version is the one it is played with. Others may work too. Close the game before you change an `.ini`.

| Mod | What happens | Settings |
|---|---|---|
| [More Jacked](https://github.com/1FalseMemory/more-jacked) | Both listen at the same place in the game. | **Take it out** |

## Works together with

- **[Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies)**: What she trains decides which muscles grow on her body. Immersive Gym Training needs Immersive Bodies.
- **[Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port)**: A page in the menu with a bar for each muscle. Optional.
- **[Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate)**: Skating trains her muscles a tiny bit, within the same daily limit as climbing and fighting. Optional.

## My other Leonida mods

- [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies): CBBE bodies with physics, soft breasts, muscles that grow and body presets
- [Immersive Clothing](https://github.com/MasterRoshiHehe/Immersive-Clothing): keeps clothes out of her body and out of each other
- [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port): a character editor and outfit menu
- [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots): more places to save outfits, on the phone
- [Immersive Keep Outfit](https://github.com/MasterRoshiHehe/Immersive-Keep-Outfit): she keeps her outfit after loading and after missions
- [Immersive Hair Growth](https://github.com/MasterRoshiHehe/Immersive-Hair-Growth): hair that grows with time
- [Immersive Needs](https://github.com/MasterRoshiHehe/Immersive-Needs): hunger and thirst
- [Immersive Showers](https://github.com/MasterRoshiHehe/Immersive-Showers): a free camera in the shower, her own spoken lines, and a towel afterwards
- [Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress): clothes off and on in layers from the wheel, with animations
- [Immersive Shop Hours](https://github.com/MasterRoshiHehe/Immersive-Shop-Hours): shops close at night
- [Immersive Mod Wheel](https://github.com/MasterRoshiHehe/Immersive-Mod-Wheel): a MODS tab in the game's own wheel
- [Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate): Skate 3 skateboarding, with the board as a weapon too
- [Immersive OStim](https://github.com/MasterRoshiHehe/Immersive-OStimLeonida): OStimGTA with the game's own look and controls (adults only)

## Credits

- **letilav0**: [VISE](https://github.com/letilav0/VISE), whose list of the game's functions showed where the gym reports.
- **1FalseMemory**: More Jacked (GPL-3.0). It was used for this at first and showed that the game reports its exercises. None of its files are in here.
- **fxceless**: VICBBE, the base of Immersive Bodies.
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code and text.

## Licence

GPL-3.0, see [LICENSE](LICENSE). It covers this mod, not the game.
