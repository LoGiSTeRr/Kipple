#!/bin/bash
# A folder with a very long path in the Trash: what gets rid of it? For a guide on kippleclean.app.
STEPS="prepare long_continue long_rename long_now long_terminal long_out" exec bash "$(dirname "$0")/trashlab.sh"
