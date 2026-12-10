#!/bin/bash
# Rebuild every model in ObraEnMarcha/Models, then verify + previews + scene preview.
# Needs Blender 4.2 LTS on PATH (download.blender.org) and Python 3 with Pillow + usd-core.
set -e
D=$(cd "$(dirname "$0")" && pwd)
python3 -I "$D/make_colormaps.py"
blender -b --python "$D/build_kenney.py"
blender -b --python "$D/build_vehicles.py"
blender -b --python "$D/build_worker_q.py"   # Quaternius worker (UsdSkel). Kenney fallback: MODELS_OUT=art3d/fallback_worker_kenney blender -b --python build_worker.py
blender -b --python "$D/build_props.py"
blender -b --python "$D/build_tools.py"
blender -b --python "$D/verify.py"
blender -b --python "$D/scene_preview.py"
python3 -I "$D/report.py"
