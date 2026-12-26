#!/bin/sh
# Makes HordeStreet.rbxl from the source files. Needs rojo and lune.
set -e
cd "$(dirname "$0")"
rojo build -o HordeStreet.rbxl
lune run tools/bake
