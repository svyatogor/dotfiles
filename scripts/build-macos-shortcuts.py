#!/usr/bin/env python3
"""Build and sign Apple Shortcuts from JXA sources in scripts/shortcuts/.

Each shortcut uses a minimal 6-action wrapper around a single JXA script that
returns JSON `{x, y, w, h}`:
  1. Run JavaScript for Mac Automation
  2. Get Dictionary from Input
  3. Find Windows (frontmost visible window)
  4. Move Window   -> Coordinates (dict.x, dict.y)
  5. Resize Window -> Dimensions  (dict.w x dict.h)
  6. Move Window   -> Coordinates (dict.x, dict.y)
"""
import argparse
import os
import plistlib
import subprocess
import tempfile
import time
import uuid

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SOURCES_DIR = os.path.join(SCRIPT_DIR, "shortcuts")

SHORTCUTS = [
    ("Center80", "center80.js", 4282601983),
]


def new_uuid():
    return str(uuid.uuid4()).upper()


def action_output(out_uuid, name, dict_key=None):
    val = {
        "OutputName": name,
        "OutputUUID": out_uuid,
        "Type": "ActionOutput",
    }
    if dict_key is not None:
        val["Aggrandizements"] = [
            {
                "Type": "WFDictionaryValueVariableAggrandizement",
                "DictionaryKey": dict_key,
            }
        ]
    return {
        "Value": val,
        "WFSerializationType": "WFTextTokenAttachment",
    }


def dict_token_string(dict_uuid, dict_key):
    return {
        "Value": {
            "attachmentsByRange": {
                "{0, 1}": {
                    "OutputName": "Dictionary",
                    "OutputUUID": dict_uuid,
                    "Type": "ActionOutput",
                    "Aggrandizements": [
                        {
                            "Type": "WFDictionaryValueVariableAggrandizement",
                            "DictionaryKey": dict_key,
                        }
                    ],
                }
            },
            "string": "\ufffc",
        },
        "WFSerializationType": "WFTextTokenString",
    }


def build_window_shortcut(js_source, icon_color):
    u_jxa = new_uuid()
    u_dict = new_uuid()
    u_win = new_uuid()

    move_to_target = {
        "WFWorkflowActionIdentifier": "is.workflow.actions.movewindow",
        "WFWorkflowActionParameters": {
            "WFWindow": action_output(u_win, "Windows"),
            "WFPosition": "Coordinates",
            "WFXCoordinate": action_output(u_dict, "Dictionary", dict_key="x"),
            "WFYCoordinate": action_output(u_dict, "Dictionary", dict_key="y"),
            "WFBringToFront": False,
        },
    }

    actions = [
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.runjavascriptforautomation",
            "WFWorkflowActionParameters": {
                "UUID": u_jxa,
                "Script": js_source,
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.detect.dictionary",
            "WFWorkflowActionParameters": {
                "UUID": u_dict,
                "WFInput": action_output(u_jxa, "JavaScript Result"),
            },
        },
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.filter.windows",
            "WFWorkflowActionParameters": {
                "UUID": u_win,
                "WFContentItemFilter": {
                    "Value": {
                        "WFActionParameterFilterPrefix": 1,
                        "WFContentPredicateBoundedDate": False,
                        "WFActionParameterFilterTemplates": [
                            {
                                "Operator": 4,
                                "Property": "App Name",
                                "Removable": True,
                                "Values": {
                                    "String": dict_token_string(u_dict, "app"),
                                },
                            },
                            {
                                "Operator": 4,
                                "Property": "Is Hidden",
                                "Removable": True,
                                "Values": {"Bool": False},
                            },
                            {
                                "Operator": 2,
                                "Property": "Width",
                                "Removable": True,
                                "Values": {"Number": 200},
                            },
                        ],
                    },
                    "WFSerializationType": "WFContentPredicateTableTemplate",
                },
                "WFContentItemSortProperty": "Window Index",
                "WFContentItemSortOrder": "Smallest First",
                "WFContentItemLimitEnabled": True,
                "WFContentItemLimitNumber": 1,
            },
        },
        move_to_target,
        {
            "WFWorkflowActionIdentifier": "is.workflow.actions.resizewindow",
            "WFWorkflowActionParameters": {
                "WFWindow": action_output(u_win, "Windows"),
                "WFConfiguration": "Dimensions",
                "WFWidth": action_output(u_dict, "Dictionary", dict_key="w"),
                "WFHeight": action_output(u_dict, "Dictionary", dict_key="h"),
                "WFBringToFront": False,
            },
        },
        move_to_target,
    ]

    return {
        "WFWorkflowActions": actions,
        "WFWorkflowClientVersion": "2612.0.4",
        "WFWorkflowHasOutputFallback": False,
        "WFWorkflowHasShortcutInputVariables": False,
        "WFWorkflowIcon": {
            "WFWorkflowIconGlyphNumber": 61440,
            "WFWorkflowIconStartColor": icon_color,
        },
        "WFWorkflowImportQuestions": [],
        "WFWorkflowInputContentItemClasses": [],
        "WFWorkflowMinimumClientVersion": 900,
        "WFWorkflowMinimumClientVersionString": "900",
        "WFWorkflowOutputContentItemClasses": [],
        "WFWorkflowTypes": [],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out-dir",
        default="/tmp/macos-shortcuts",
        help="Directory for signed .shortcut files (default: /tmp/macos-shortcuts)",
    )
    parser.add_argument(
        "--mode",
        default="anyone",
        choices=["anyone", "people-who-know-me"],
        help="Signing mode passed to `shortcuts sign` (default: anyone)",
    )
    parser.add_argument(
        "--open",
        action="store_true",
        dest="open_after",
        help="Open built .shortcut files in Shortcuts.app for import",
    )
    args = parser.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)
    built = []

    with tempfile.TemporaryDirectory() as tmp:
        for name, js_file, color in SHORTCUTS:
            src_path = os.path.join(SOURCES_DIR, js_file)
            with open(src_path, "r", encoding="utf-8") as f:
                js_source = f.read()

            unsigned_path = os.path.join(tmp, f"{name}.unsigned.shortcut")
            signed_path = os.path.join(args.out_dir, f"{name}.shortcut")

            with open(unsigned_path, "wb") as f:
                plistlib.dump(
                    build_window_shortcut(js_source, color),
                    f,
                    fmt=plistlib.FMT_BINARY,
                )

            sign_cmd = [
                "shortcuts",
                "sign",
                "--mode",
                args.mode,
                "--input",
                unsigned_path,
                "--output",
                signed_path,
            ]
            # Apple's signing service occasionally returns transient 502s,
            # which `shortcuts sign` surfaces as "The file doesn't exist."
            for attempt in range(1, 4):
                result = subprocess.run(sign_cmd)
                if result.returncode == 0:
                    break
                if attempt == 3:
                    raise subprocess.CalledProcessError(result.returncode, sign_cmd)
                time.sleep(1)
            built.append(signed_path)
            print(f"Built: {signed_path}")

    if args.open_after and built:
        subprocess.run(["open", *built], check=True)


if __name__ == "__main__":
    main()
