#!/bin/bash
# Valdrya: O Reino Perdido (PortMaster). Só acha o PortMaster e o jogo; o resto é valdrya/run.sh,
# que vem junto com cada versão nova do jogo.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source "$controlfolder/control.txt"
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="$(cd "$(dirname "$0")" && pwd)/valdrya"
cd "$GAMEDIR" || exit 1

true > "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
$ESUDO chmod +x "$GAMEDIR/powerboat.aarch64"
pm_platform_helper "$GAMEDIR/powerboat.aarch64"

bash "$GAMEDIR/run.sh"

pm_finish
