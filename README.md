# Alone in the Dark: The New Nightmare — Simple Borderless Fullscreen Windows 11 Fix

This is a lightweight fix to play the game on modern systems with a proper borderless window. It preserves the original aspect ratio by adding black pillarboxing (black bars on the sides) without modifying any of the original game executables.

## Files Included
- `config.ini` — Configuration file to set your desired render resolution.
- `launch.ps1` — The core script that reads the configuration, launches the game, and handles the borderless window, black background, and taskbar management.
- `play.bat` — A simple launcher to start the game directly outside of Steam.
- `README.md` — This instruction file.

## Installation
1. Download the release files (`config.ini`, `launch.ps1`, `play.bat`).
2. Place all the downloaded files directly into your game's root folder (the same folder that contains `alone4.exe`).
   - **For Steam users**: Right-click the game in your Steam Library -> **Manage** -> **Browse local files**.

## Configuration
Open `config.ini` in any text editor (such as Notepad) to change your desired game resolution.
The default is `1920x1440` (a 4:3 resolution, which is ideal for both 1080p and 1440p displays).

```ini
[Resolution]
Width=1920
Height=1440
```

## How to Use

### Option A: Launching via Steam (Recommended)
You can configure Steam to launch the game with the fix automatically:
1. In your Steam Library, right-click **Alone in the Dark: The New Nightmare** and select **Properties**.
2. In the **General** tab, locate the **Launch Options** field.
3. Paste the following exact text into the box:

```
powershell -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$d=Split-Path '%command%'; & (Join-Path $d 'launch.ps1')" %command%
```
4. Click the green **Play** button in Steam. The game will launch seamlessly with the fix applied.

### Option B: Launching without Steam
Simply double-click the `play.bat` file you placed in the game folder. 

## Features
- **Configurable Resolution**: Reads the resolution dynamically from `config.ini`.
- **Borderless Window**: Removes standard Windows borders and forces the game to render at your specified resolution.
- **Black Background**: Creates a solid black background layer behind the game to completely hide your desktop.
- **Taskbar Management**: Hides the Windows taskbar while you are playing and seamlessly restores it when you `Alt+Tab` or exit the game.
