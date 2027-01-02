#!/bin/bash

XPLANE_PLUGIN_DIR="$HOME/X-Plane 12/Resources/plugins/X-RAAS2"

case "$(uname)" in
Linux)
    echo "copying lin_x64/X-RAAS2.xpl to ${XPLANE_PLUGIN_DIR}"
	cp -r -v lin_x64 "${XPLANE_PLUGIN_DIR}"
    echo "copying win_x64/X-RAAS2.xpl to ${XPLANE_PLUGIN_DIR}"
	cp -r -v win_x64 "${XPLANE_PLUGIN_DIR}"
	;;
Darwin)
    echo "copying mac_x64/X-RAAS2.xpl to ${XPLANE_PLUGIN_DIR}"
	cp -r -v mac_x64 "${XPLANE_PLUGIN_DIR}"
    echo "removing quarantine"
    xattr -dr com.apple.quarantine "${XPLANE_PLUGIN_DIR}"
	;;
*)
	echo "Unsupported platform" >&2
	exit 1
	;;
esac