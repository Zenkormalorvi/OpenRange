#!/bin/bash
# Open Range - launcher for muOS (and other PortMaster systems).
# Copy this file to ROMS/Ports/ and the openrange/ folder to ports/.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -f "/mnt/mmc/MUOS/PortMaster/control.txt" ]; then
  controlfolder="/mnt/mmc/MUOS/PortMaster"
elif [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="/$directory/ports/openrange"
cd "$GAMEDIR"
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

# Settings and best scores live next to the game.
mkdir -p "$GAMEDIR/save"
export XDG_DATA_HOME="$GAMEDIR/save"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

GAME="$GAMEDIR/openrange.love"
runtime="love_11.5"

# Fetch PortMaster's LÖVE runtime if it is missing (needs Wi-Fi once).
if [ ! -f "$controlfolder/runtimes/${runtime}/love.txt" ] && [ ! -f "$controlfolder/libs/${runtime}.squashfs" ] && [ -f "$controlfolder/harbourmaster" ]; then
  $ESUDO $controlfolder/harbourmaster --quiet --no-check runtime_check "${runtime}.squashfs"
fi

if [ -f "$controlfolder/runtimes/${runtime}/love.txt" ]; then
  # PortMaster's LÖVE runtime: sets LOVE_BINARY, LOVE_RUN and LOVE_GPTK.
  source "$controlfolder/runtimes/${runtime}/love.txt"
  $GPTOKEYB "$LOVE_GPTK" &
  type pm_platform_helper >/dev/null 2>&1 && pm_platform_helper "$LOVE_BINARY"
  $LOVE_RUN "$GAME"
elif command -v love >/dev/null 2>&1; then
  # A system-wide LÖVE.
  $GPTOKEYB "love" &
  type pm_platform_helper >/dev/null 2>&1 && pm_platform_helper "$(command -v love)"
  love "$GAME"
else
  echo "No LÖVE runtime found. Install love_11.5 from PortMaster > Options > Runtime Manager."
  type pm_message >/dev/null 2>&1 && pm_message "Install the love_11.5 runtime in PortMaster first." && sleep 5
fi

$ESUDO kill -9 $(pidof gptokeyb) 2>/dev/null
type pm_finish >/dev/null 2>&1 && pm_finish
