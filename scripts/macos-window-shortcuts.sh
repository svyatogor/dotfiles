#!/usr/bin/env bash
# Manages native macOS window tiling, Spaces, and Stage Manager shortcuts.
#
# Subcommands:
#   bootstrap            Apply unless disabled on this machine (used by mise bootstrap)
#   enable | apply       Enable and apply shortcuts (clears local disable marker)
#   disable              Disable on this machine and restore affected macOS defaults
#   enable-hammerspoon   Enable the Hammerspoon window_management module
#   disable-hammerspoon  Disable only the Hammerspoon layer (keep native shortcuts)
#   status               Print current state on this machine
set -euo pipefail

STATE_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/macos-window-shortcuts"
DISABLED_MARKER="$STATE_DIR/disabled"
HS_DISABLED_MARKER="$STATE_DIR/hammerspoon-disabled"

ESC=$'\033'
BS=$'\010'

# Managed NSGlobalDomain NSUserKeyEquivalents entries (full menu paths avoid
# colliding with app-specific items like Edit -> Fill or Format -> Left).
MENU_KEYS=(
  "${ESC}Window${ESC}Move & Resize${ESC}Left"
  "${ESC}Window${ESC}Move & Resize${ESC}Right"
  "${ESC}Window${ESC}Fill"
  "${ESC}Window${ESC}Center"
  "${ESC}Window${ESC}Move & Resize${ESC}Return to Previous Size"
  "${ESC}Window${ESC}Move & Resize${ESC}Left & Right"
  "${ESC}Window${ESC}Move & Resize${ESC}Right & Left"
  "${ESC}Window${ESC}Move & Resize${ESC}Left & Quarters"
  "${ESC}Window${ESC}Move & Resize${ESC}Right & Quarters"
  "${ESC}Window${ESC}Move & Resize${ESC}Top Right"
  "${ESC}Window${ESC}Move & Resize${ESC}Bottom Right"
  "${ESC}Window${ESC}Remove Window from Set"
  "${ESC}Window${ESC}Move to Studio Display"
  "${ESC}Window${ESC}Move to Built-in Retina Display"
)

MENU_VALUES=(
  "^~h"
  "^~l"
  "^~."
  "^~c"
  "^~r"
  "^\$H"
  "^\$L"
  "^~\$H"
  "^~\$L"
  "^~i"
  "^~m"
  "^~${BS}"
  "^\$O"
  "^\$O"
)

# Symbolic hotkey IDs (com.apple.symbolichotkeys).
readonly HK_FOCUS_NEXT_WINDOW=51
readonly HK_SPACE_LEFT=79
readonly HK_SPACE_RIGHT=81
readonly HK_DESKTOP_1=118
readonly HK_DESKTOP_2=119
readonly HK_DESKTOP_3=120
readonly HK_DESKTOP_4=121
readonly HK_DESKTOP_5=122

# NSEventModifierFlags bitmasks.
readonly MOD_CTRL=$((1 << 18))     # 0x040000
readonly MOD_OPT=$((1 << 19))      # 0x080000
readonly MOD_FUNCTION=$((1 << 23)) # 0x800000 (set by macOS on arrow keys)

# Key specs as "<ascii>:<kVK_keycode>" (HIToolbox Events.h; 65535 = non-ASCII).
readonly ASCII_NONE=65535
readonly KEY_TAB="9:$((0x30))"
readonly KEY_LBRACKET="91:$((0x21))"
readonly KEY_RBRACKET="93:$((0x1E))"
readonly KEY_1="49:$((0x12))"
readonly KEY_2="50:$((0x13))"
readonly KEY_3="51:$((0x14))"
readonly KEY_4="52:$((0x15))"
readonly KEY_5="53:$((0x17))"
readonly KEY_F4="${ASCII_NONE}:$((0x76))"
readonly KEY_LEFT="${ASCII_NONE}:$((0x7B))"
readonly KEY_RIGHT="${ASCII_NONE}:$((0x7C))"

is_disabled() {
  [[ "${MACOS_WINDOW_SHORTCUTS:-1}" == "0" || -f "$DISABLED_MARKER" ]]
}

set_symbolic_hotkey() {
  local id="$1"
  local enabled="$2"
  local key_spec="$3"
  local modifiers="$4"
  local ascii keycode
  IFS=: read -r ascii keycode <<< "$key_spec"
  local bool_tag="<false/>"

  if [[ "$enabled" == "true" ]]; then
    bool_tag="<true/>"
  fi

  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$id" \
    "<dict><key>enabled</key>${bool_tag}<key>value</key><dict><key>parameters</key><array><integer>${ascii}</integer><integer>${keycode}</integer><integer>${modifiers}</integer></array><key>type</key><string>standard</string></dict></dict>"
}

set_bool_if_changed() {
  local domain="$1"
  local key="$2"
  local desired="$3"
  local expected_num="0"
  local current=""

  if [[ "$desired" == "true" ]]; then
    expected_num="1"
  fi

  current="$(defaults read "$domain" "$key" 2>/dev/null || true)"
  if [[ "$current" != "$expected_num" ]]; then
    defaults write "$domain" "$key" -bool "$desired"
    return 0
  fi
  return 1
}

activate_settings() {
  local activator="/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings"
  if [[ -x "$activator" ]]; then
    "$activator" -u
  fi
}

reload_hammerspoon() {
  if ! pgrep -x Hammerspoon >/dev/null 2>&1; then
    return 0
  fi

  local hs_bin=""
  local candidate
  for candidate in \
    "$(command -v hs 2>/dev/null || true)" \
    "/Applications/Hammerspoon.app/Contents/Frameworks/hs/hs" \
    "$HOME/Applications/Hammerspoon.app/Contents/Frameworks/hs/hs"; do
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      hs_bin="$candidate"
      break
    fi
  done

  if [[ -n "$hs_bin" ]]; then
    "$hs_bin" -c "hs.reload()" >/dev/null 2>&1 || true
  fi
}

apply_shortcuts() {
  local i
  for i in "${!MENU_KEYS[@]}"; do
    defaults write -g NSUserKeyEquivalents -dict-add "${MENU_KEYS[$i]}" "${MENU_VALUES[$i]}"
  done

  set_symbolic_hotkey "$HK_FOCUS_NEXT_WINDOW" true "$KEY_TAB" "$((MOD_CTRL | MOD_OPT))"
  set_symbolic_hotkey "$HK_SPACE_LEFT" true "$KEY_LBRACKET" "$((MOD_CTRL | MOD_OPT))"
  set_symbolic_hotkey "$HK_SPACE_RIGHT" true "$KEY_RBRACKET" "$((MOD_CTRL | MOD_OPT))"
  set_symbolic_hotkey "$HK_DESKTOP_1" true "$KEY_1" "$MOD_OPT"
  set_symbolic_hotkey "$HK_DESKTOP_2" true "$KEY_2" "$MOD_OPT"
  set_symbolic_hotkey "$HK_DESKTOP_3" true "$KEY_3" "$MOD_OPT"
  set_symbolic_hotkey "$HK_DESKTOP_4" true "$KEY_4" "$MOD_OPT"
  set_symbolic_hotkey "$HK_DESKTOP_5" true "$KEY_5" "$MOD_OPT"

  # Keep Desktop 1..5 order fixed and auto-hide Stage Manager strip so tiling
  # gets full screen width. Restart Dock only if a value actually changed.
  local dock_changed=0
  if set_bool_if_changed com.apple.dock mru-spaces false; then
    dock_changed=1
  fi
  if set_bool_if_changed com.apple.WindowManager AutoHide true; then
    dock_changed=1
  fi

  activate_settings
  if [[ "$dock_changed" -eq 1 ]]; then
    killall Dock >/dev/null 2>&1 || true
  fi
  reload_hammerspoon
}

remove_managed_menu_keys() {
  local current_json
  if ! current_json="$(defaults export -g - | plutil -extract NSUserKeyEquivalents json -o - - 2>/dev/null)"; then
    return 0
  fi

  if ! command -v jq >/dev/null 2>&1; then
    echo "jq is required to selectively remove NSUserKeyEquivalents entries" >&2
    return 1
  fi

  local keys_json
  keys_json="$(printf '%s\0' "${MENU_KEYS[@]}" | jq -Rs 'split("\u0000")[:-1]')"

  local filtered_json
  filtered_json="$(printf '%s' "$current_json" | jq -c --argjson keys "$keys_json" 'del(.[$keys[]])')"

  if [[ "$filtered_json" == "{}" ]]; then
    defaults delete -g NSUserKeyEquivalents >/dev/null 2>&1 || true
  else
    local xml
    xml="$(printf '%s' "$filtered_json" | plutil -convert xml1 -o - -)"
    defaults write -g NSUserKeyEquivalents "$xml"
  fi
}

reset_shortcuts() {
  remove_managed_menu_keys

  # Restore affected symbolic hotkeys to stock macOS defaults.
  set_symbolic_hotkey "$HK_FOCUS_NEXT_WINDOW" true "$KEY_F4" "$MOD_CTRL"
  set_symbolic_hotkey "$HK_SPACE_LEFT" true "$KEY_LEFT" "$((MOD_CTRL | MOD_FUNCTION))"
  set_symbolic_hotkey "$HK_SPACE_RIGHT" true "$KEY_RIGHT" "$((MOD_CTRL | MOD_FUNCTION))"
  set_symbolic_hotkey "$HK_DESKTOP_1" false "$KEY_1" "$MOD_CTRL"
  set_symbolic_hotkey "$HK_DESKTOP_2" false "$KEY_2" "$MOD_CTRL"
  set_symbolic_hotkey "$HK_DESKTOP_3" false "$KEY_3" "$MOD_CTRL"
  set_symbolic_hotkey "$HK_DESKTOP_4" false "$KEY_4" "$MOD_CTRL"
  set_symbolic_hotkey "$HK_DESKTOP_5" false "$KEY_5" "$MOD_CTRL"

  activate_settings
  reload_hammerspoon
}

print_status() {
  local native_state="enabled"
  local hs_state="enabled"

  if is_disabled; then
    native_state="disabled"
    hs_state="disabled"
  elif [[ -f "$HS_DISABLED_MARKER" ]]; then
    hs_state="disabled"
  fi

  echo "macOS window shortcuts: $native_state"
  echo "Hammerspoon window module: $hs_state"
}

cmd="${1:-bootstrap}"

case "$cmd" in
  bootstrap)
    if is_disabled; then
      echo "macOS window shortcuts disabled on this machine; skipping."
      exit 0
    fi
    apply_shortcuts
    echo "Applied macOS window shortcuts."
    ;;
  enable|apply)
    rm -f "$DISABLED_MARKER"
    apply_shortcuts
    echo "Enabled macOS window shortcuts (relaunch open apps to refresh menu bindings)."
    ;;
  disable)
    mkdir -p "$STATE_DIR"
    touch "$DISABLED_MARKER"
    reset_shortcuts
    echo "Disabled macOS window shortcuts and restored affected macOS defaults."
    ;;
  enable-hammerspoon)
    rm -f "$HS_DISABLED_MARKER"
    reload_hammerspoon
    echo "Enabled Hammerspoon window management module."
    ;;
  disable-hammerspoon)
    mkdir -p "$STATE_DIR"
    touch "$HS_DISABLED_MARKER"
    reload_hammerspoon
    echo "Disabled Hammerspoon window management module (native macOS shortcuts kept)."
    ;;
  status)
    print_status
    ;;
  *)
    echo "Usage: $0 {bootstrap|enable|apply|disable|enable-hammerspoon|disable-hammerspoon|status}" >&2
    exit 1
    ;;
esac
