#!/usr/bin/env bash
# Adds kanata-style home row mods to a layout saved from usevia.app
# (Configure → Save + Load → Save). Load the result back the same way.
#
#   ./home-row-mods.sh ~/Downloads/nuphy_air75_v2.layout.json
set -euo pipefail

in=${1:?usage: $0 <via-layout.json> [out.json]}
out=${2:-${in%.json}.hrm.json}

# Matrix is 6x17, key index = row * 17 + col (from the VIA definition).
jq '
  def at(r; c): r * 17 + c;
  def transparent: all(.[]; . == "KC_TRNS" or . == "KC_NO" or . == "_______");

  # nav layer: first empty layer after the base one, otherwise layer 2 (Win base)
  (.layers | to_entries | map(select(.key > 0 and (.value | transparent))) | first.key // 2) as $nav
  # F-row: plain F1–F12, media/brightness behind Fn (swap layers 0 and 1)
  | .layers[0][1:13] as $media
  | .layers[0][1:13] = .layers[1][1:13]
  | .layers[1][1:13] = $media
  | .layers[0][at(3; 0)]  = "MT(MOD_LCTL,KC_ESC)"
  | .layers[0][at(3; 1)]  = "MT(MOD_LSFT,KC_A)"
  | .layers[0][at(3; 3)]  = "MT(MOD_LALT,KC_D)"
  | .layers[0][at(3; 4)]  = "MT(MOD_LCTL,KC_F)"
  | .layers[0][at(3; 5)]  = "MT(MOD_LGUI,KC_G)"
  | .layers[0][at(3; 6)]  = "MT(MOD_RGUI,KC_H)"
  | .layers[0][at(3; 7)]  = "MT(MOD_RCTL,KC_J)"
  | .layers[0][at(3; 8)]  = "MT(MOD_RALT,KC_K)"
  | .layers[0][at(3; 10)] = "MT(MOD_RSFT,KC_SCLN)"
  | .layers[0][at(5; 6)]  = "LT(\($nav),KC_SPC)"
  | .layers[$nav] |= map("KC_TRNS")
  | .layers[$nav][at(3; 4)] = "KC_CAPS"
  | .layers[$nav][at(3; 6)] = "KC_LEFT"
  | .layers[$nav][at(3; 7)] = "KC_DOWN"
  | .layers[$nav][at(3; 8)] = "KC_UP"
  | .layers[$nav][at(3; 9)] = "KC_RGHT"
' "$in" > "$out"

echo "nav layer: $(jq -r '.layers[0][91]' "$out")"
echo "written: $out"
