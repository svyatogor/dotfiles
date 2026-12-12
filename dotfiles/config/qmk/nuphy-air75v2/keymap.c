// Copyright 2024  Evgeny Kapusta (@ryodeushii)
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ansi.h"
#include QMK_KEYBOARD_H
#include "common/wireless.h"

// Home row mods, as in ~/.config/kanata/kanata.kbd
#define NAV 6

#define ESC_CTL LCTL_T(KC_ESC)
#define HM_A    LSFT_T(KC_A)
#define HM_D    LALT_T(KC_D)
#define HM_F    LCTL_T(KC_F)
#define HM_G    LGUI_T(KC_G)
#define HM_H    RGUI_T(KC_H)
#define HM_J    RCTL_T(KC_J)
#define HM_K    RALT_T(KC_K)
#define HM_SCLN RSFT_T(KC_SCLN)
#define SPC_NAV LT(NAV, KC_SPC)

// Home row keys resolve as kanata's tap-hold-release; space and caps only
// hold after the tapping term, so fast typing never triggers nav.
bool get_permissive_hold(uint16_t keycode, keyrecord_t *record) {
    return keycode != SPC_NAV && keycode != ESC_CTL;
}

// Before the keyboard leaves for another Bluetooth channel, tell the host
// it is leaving: F18/F19/F20 for channel 1/2/3. Hammerspoon then sends the
// mouse to the same machine. The link changes on release, so the key
// reaches the current host first.
bool pre_process_record_user(uint16_t keycode, keyrecord_t *record) {
    if (record->event.pressed && keycode >= LNK_BLE1 && keycode <= LNK_BLE3) {
        nuphy_wireless_status_t status;
        nuphy_wireless_get_status(&status);
        uint8_t target = LINK_BT_1 + (keycode - LNK_BLE1);

        if (status.link_mode >= LINK_BT_1 && status.link_mode <= LINK_BT_3 && status.link_mode != target) {
            tap_code(KC_F18 + (keycode - LNK_BLE1));
        }
    }
    return true;
}

// Ambient strip (side LEDs 6..11) shows the active link; LEDs 0..5 stay with
// the firmware for battery and charging. Runs after side_led_show(), so it
// overrides whatever ambient mode is selected. Side brightness must stay
// above zero, otherwise the firmware powers the side LEDs off.
extern RGB side_leds[];

static const RGB link_colors[] = {
    [LINK_RF_24] = {0x20, 0x18, 0x00}, // 2.4G: amber
    [LINK_BT_1]  = {0x00, 0x00, 0x30}, // BT1: blue
    [LINK_BT_2]  = {0x00, 0x28, 0x00}, // BT2: green
    [LINK_BT_3]  = {0x20, 0x00, 0x20}, // BT3: purple
    [LINK_USB]   = {0x00, 0x00, 0x00}, // cable: dark
};

void housekeeping_task_user(void) {
    nuphy_wireless_status_t status;
    nuphy_wireless_get_status(&status);
    RGB color = status.link_mode <= LINK_USB ? link_colors[status.link_mode] : link_colors[LINK_USB];

    for (uint8_t i = SIDE_LINE; i < SIDE_LED_NUM; i++) {
        side_leds[i] = color;
    }
}

// clang-format off
const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {
// layer Mac
[0] = LAYOUT_ansi_84(
	KC_ESC, 	KC_F1,  	KC_F2,  	KC_F3, 		KC_F4,  	KC_F5,  	KC_F6,  	KC_F7,  	KC_F8,  	KC_F9, 		KC_F10, 	KC_F11, 	KC_F12, 	MAC_PRTA,	KC_INS,		KC_DEL,
	KC_GRV, 	KC_1,   	KC_2,   	KC_3,  		KC_4,   	KC_5,   	KC_6,   	KC_7,   	KC_8,   	KC_9,  		KC_0,   	KC_MINS,	KC_EQL, 				KC_BSPC,	KC_PGUP,
	KC_TAB, 	KC_Q,   	KC_W,   	KC_E,  		KC_R,   	KC_T,   	KC_Y,   	KC_U,   	KC_I,   	KC_O,  		KC_P,   	KC_LBRC,	KC_RBRC,				KC_BSLS,	KC_PGDN,
	ESC_CTL,	HM_A,   	KC_S,   	HM_D,  		HM_F,   	HM_G,   	HM_H,   	HM_J,   	HM_K,   	KC_L,  		HM_SCLN,	KC_QUOT, 	 						KC_ENT,		KC_HOME,
	KC_LSFT,				KC_Z,   	KC_X,   	KC_C,  		KC_V,   	KC_B,   	KC_N,   	KC_M,   	KC_COMM,	KC_DOT,		KC_SLSH,				KC_RSFT,	KC_UP,		KC_END,
	KC_LCTL,	KC_LALT,	KC_LGUI,								SPC_NAV, 							KC_RGUI,	MO(1),   	KC_RCTL,				KC_LEFT,	KC_DOWN,    KC_RGHT),

// layer Mac Fn
[1] = LAYOUT_ansi_84(
	QK_BOOT, 	KC_BRID,  	KC_BRIU,  	MAC_TASK,	MAC_SEARCH, MAC_VOICE,  MAC_DND,    KC_MPRV,  	KC_MPLY,  	KC_MNXT, 	KC_MUTE, 	KC_VOLD, 	KC_VOLU, 	MAC_PRT,	_______,	_______,
	_______, 	LNK_BLE1,  	LNK_BLE2,  	LNK_BLE3,  	LNK_RF,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 	_______,	            _______,
	_______, 	_______,   	_______,   	_______,   	_______,   	_______,   	DEBOUNCE_PRESS_DEC,   	DEBOUNCE_PRESS_SHOW,   	DEBOUNCE_PRESS_INC,   	TOG_DEEP_SLEEP,  	TOG_USB_SLP,   	DEV_RESET,	SLEEP_MODE, BAT_SHOW,	            _______,
	TOG_CAPS_IND,	SLEEP_TIMEOUT_DEC,   	SLEEP_TIMEOUT_SHOW,   	SLEEP_TIMEOUT_INC,  	_______,   	_______,   	DEBOUNCE_RELEASE_DEC,	DEBOUNCE_RELEASE_SHOW,   	DEBOUNCE_RELEASE_INC,   	_______,  	_______,	_______, 	_______,	                            _______,
	_______,				_______,   	_______,   	RGB_TEST,  	_______,    _______,   	MO(5),	MO(4), 		RM_SPDD,	RM_SPDU,	_______,	_______,	            RM_VALU,    _______,
	_______,	_______,	_______,						_______, 							_______,	MO(1),   	_______,				RM_NEXT,	RM_VALD,    RM_HUEU),

// layer win
[2] = LAYOUT_ansi_84(
	KC_ESC, 	KC_F1,  	KC_F2,  	KC_F3, 		KC_F4,  	KC_F5,  	KC_F6,  	KC_F7,  	KC_F8,  	KC_F9, 		KC_F10, 	KC_F11, 	KC_F12, 	KC_PSCR,	KC_INS,		KC_DEL,
	KC_GRV, 	KC_1,   	KC_2,   	KC_3,  		KC_4,   	KC_5,   	KC_6,   	KC_7,   	KC_8,   	KC_9,  		KC_0,   	KC_MINS,	KC_EQL, 				KC_BSPC,	KC_PGUP,
	KC_TAB, 	KC_Q,   	KC_W,   	KC_E,  		KC_R,   	KC_T,   	KC_Y,   	KC_U,   	KC_I,   	KC_O,  		KC_P,   	KC_LBRC,	KC_RBRC,				KC_BSLS,	KC_PGDN,
	KC_CAPS,	KC_A,   	KC_S,   	KC_D,  		KC_F,   	KC_G,   	KC_H,   	KC_J,   	KC_K,   	KC_L,  		KC_SCLN,	KC_QUOT, 	 						KC_ENT,		KC_HOME,
	KC_LSFT,				KC_Z,   	KC_X,   	KC_C,  		KC_V,   	KC_B,   	KC_N,   	KC_M,   	KC_COMM,	KC_DOT,		KC_SLSH,				KC_RSFT,	KC_UP,		KC_END,
	KC_LCTL,	KC_LGUI,	KC_LALT,								KC_SPC, 							KC_RALT,	MO(3),   	KC_RCTL,				KC_LEFT,	KC_DOWN,    KC_RGHT),

// layer win Fn
[3] = LAYOUT_ansi_84(
	_______, 	KC_BRID,  	KC_BRIU,  	_______, 	    _______,  	_______,  	_______,  	KC_MPRV,  	KC_MPLY,  	KC_MNXT, 	KC_MUTE, 	KC_VOLD, 	KC_VOLU, 	KC_PSCR,	_______,	_______,
	_______, 	LNK_BLE1,  	LNK_BLE2,  	LNK_BLE3,  	LNK_RF,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 	_______,	            _______,
	_______, 	_______,   	_______,   	_______,   	_______,   	_______,   	DEBOUNCE_PRESS_DEC,   	DEBOUNCE_PRESS_SHOW,   	DEBOUNCE_PRESS_INC,   	TOG_DEEP_SLEEP,  	TOG_USB_SLP,   	DEV_RESET,	SLEEP_MODE, BAT_SHOW,	            _______,
	TOG_CAPS_IND,	SLEEP_TIMEOUT_DEC,   	SLEEP_TIMEOUT_SHOW,   	SLEEP_TIMEOUT_INC,  	_______,   	_______,   	DEBOUNCE_RELEASE_DEC,	DEBOUNCE_RELEASE_SHOW,   	DEBOUNCE_RELEASE_INC,   	_______,  	_______,	_______, 	_______,	                            _______,
	_______,				_______,   	_______,   	RGB_TEST,  	_______,    _______,   	MO(5),	MO(4), 		RM_SPDD,	RM_SPDU,	_______,	_______,	            RM_VALU,    _______,
	_______,	_______,	_______,						_______, 							_______,	MO(3),		_______,				RM_NEXT,    RM_VALD,	RM_HUEU),

// layer 4
[4] = LAYOUT_ansi_84(
	_______, 	_______,  	_______,  	_______, 	_______,  	_______,  	_______,  	_______,  	_______,  	_______, 	_______, 	_______, 	_______, 	_______,	_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______,	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,	_______, 	 						_______,	_______,
	_______,				_______,   	_______,   	_______,  	_______,   	_______,   	_______,	_______, 	SIDE_SPD,	SIDE_SPI,	_______,	_______,	            SIDE_VAI,   _______,
	_______,	_______,	_______,						_______, 							_______,	MO(4),   	_______,				SIDE_MOD,	SIDE_VAD,   SIDE_HUI),

// layer 5
[5] = LAYOUT_ansi_84(
	_______, 	_______,  	_______,  	_______, 	_______,  	_______,  	_______,  	_______,  	_______,  	_______, 	_______, 	_______, 	_______, 	_______,	_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______,	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,	_______, 	 						_______,	_______,
	_______,				_______,   	_______,   	_______,  	_______,   	_______,   	_______,	_______, 	AMBIENT_SPD,	AMBIENT_SPI,	_______,	_______,	            AMBIENT_VAI,   _______,
	_______,	_______,	_______,						_______, 							_______,	MO(5),   	_______,				AMBIENT_MOD,	AMBIENT_VAD,   AMBIENT_HUI),

// layer nav (hold space)
[NAV] = LAYOUT_ansi_84(
	_______, 	_______,  	_______,  	_______, 	_______,  	_______,  	_______,  	_______,  	_______,  	_______, 	_______, 	_______, 	_______, 	_______,	_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______, 	_______,   	_______,   	_______,  	_______,   	_______,   	_______,   	_______,   	_______,   	_______,  	_______,   	_______,	_______, 				_______,	_______,
	_______,	_______,   	_______,   	_______,  	KC_CAPS,   	_______,   	KC_LEFT,   	KC_DOWN,   	KC_UP,   	KC_RGHT,  	_______,	_______, 	 						_______,	_______,
	_______,				_______,   	_______,   	_______,  	_______,   	_______,   	_______,	_______, 	_______,	_______,	_______,	_______,	            _______,   _______,
	_______,	_______,	_______,						_______, 							_______,	_______,   	_______,				_______,	_______,   _______),

};
// clang-format on
