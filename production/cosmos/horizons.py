"""Reproduce sky panoramas and the descent sector without saving the .blend."""
import json
import sys
from math import pi, radians, sin, cos, tau
from pathlib import Path

import bpy
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parents[1] / "build/cosmos"
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
from soft_limb import soften


COAST = {"violet_orbit": 13, "lilac_orbit": 12, "azure_orbit": 11}


def stand(camera, scene, disc):
    # Sample the original atlas at the same longitude as the violet harbour.
    # No assumption that the other discs have the same orientation in space.
    rim = next(obj for obj in scene.objects if obj.get("v10") == 4*disc+2)
    land = next(obj for obj in scene.objects if obj.get("atlas_no") == disc
                and obj.type == "MESH" and not obj.hide_render)
    p, q = (rim.data.vertices[i].co for i in (0, 9))
    axis = (q-p).normalized()
    normal = (q+p).normalized()
    phi = tau*(1/3 - .112 - 587/3522)
    up = (normal*cos(phi)+axis.cross(normal)*sin(phi)).normalized()
    origin = land.location + axis*(.6*(101/410-.5))
    local = land.matrix_world.inverted()
    ok, point, _, _ = land.ray_cast(local @ (origin+up*1.1), local.to_3x3() @ (-up))
    if not ok:
        raise ValueError(f"No ground for camera {disc}")
    camera.location = land.matrix_world @ point + up*(1.8/320000.)
    right = up.cross(axis).normalized()
    camera.rotation_euler = Matrix((right, axis.cross(right), axis)).transposed().to_euler()
    print("STAND", disc, camera.location, camera.rotation_euler, flush=True)


def setup_camera(scene, coast):
    data = bpy.data.cameras.new("Horizon")
    camera = bpy.data.objects.new("Horizon", data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    data.type = "PANO"
    data.panorama_type = "EQUIRECTANGULAR"
    data.lens = 18
    data.sensor_fit = "HORIZONTAL"
    data.sensor_width = 36
    data.clip_end = 160
    if coast:
        if coast == 13:
            camera.location = (1.8922343254089355, -4.125509262084961, 0.2760503888130188)
            camera.rotation_euler = (-pi/2, 1.9142770767211914, -1.226374864578247)
        else:
            stand(camera, scene, coast)
        data.clip_start = 1e-6
        start = 4*coast+2
        for obj in scene.objects:
            if (obj.get("atlas_no") == coast or obj.get("v10") in range(start, start+4)
                    or obj.get("cap") in (start+2, start+3)):
                obj.hide_render = True
    else:
        # At F2, exclude the large-scale atoll. Godot supplies the near debris.
        camera.location = (3, 0, 0)
        camera.rotation_euler = (pi/2, 0, pi/2)
        data.clip_start = 1.28
    return data


def render(scene, name):
    coast = COAST.get(name)
    close = name == "descent"
    scene.frame_set(102 if coast else 100)
    data = setup_camera(scene, coast)
    if close:
        # Must match the centre and angular extent in PrologueSky.gd.
        yaw = -81.6583
        data.longitude_min, data.longitude_max = radians(yaw-30), radians(yaw+30)
        data.latitude_min, data.latitude_max = radians(-17.5), radians(17.5)
    else:
        data.longitude_min, data.longitude_max = -pi, pi
        data.latitude_min, data.latitude_max = -pi/2, pi/2
    scene.render.resolution_x, scene.render.resolution_y = (3072, 1792) if close else (4096, 2048)
    scene.cycles.samples = 32 if close else 16
    scene.render.filepath = str(OUTPUT / (name + ".png"))
    scene.frame_set(scene.frame_current)
    if scene.camera.data != data:
        raise RuntimeError(f"Timeline changed the camera for {name}")
    bpy.ops.render.render(write_still=True)


def main():
    if Path(bpy.data.filepath).resolve() != HERE / "Ellipse-Atoll.blend":
        raise ValueError("Open Ellipse-Atoll.blend before running horizons.py")
    scene = bpy.context.scene
    # Rendering re-evaluates the timeline. Unbind the overview cameras in this
    # process, or the last marker (74) takes over even after scene.camera is set.
    for marker in scene.timeline_markers:
        marker.camera = None
    scene.render.engine = "CYCLES"
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.use_persistent_data = True
    scene.cycles.use_animated_seed = False
    prefs = bpy.context.preferences.addons["cycles"].preferences
    if prefs.get_devices_for_type("OPTIX"):
        prefs.compute_device_type = "OPTIX"
        prefs.refresh_devices()
        for device in prefs.devices:
            device.use = device.type == "OPTIX"
        scene.cycles.device = "GPU" if any(d.use for d in prefs.devices) else "CPU"
    else:
        scene.cycles.device = "CPU"
    for obj in scene.objects:
        if "weather" in obj:
            soften(obj["weather"], obj)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    names = ("lilac_orbit", "azure_orbit") if "--chapter" in sys.argv else ("orbit", "descent", *COAST)
    visibility = [(obj, obj.hide_render) for obj in scene.objects]
    for name in names:
        for obj, hidden in visibility:
            obj.hide_render = hidden
        render(scene, name)
    print("RESULT", json.dumps({"directory": str(OUTPUT), "views": names}))


if __name__ == "__main__":
    main()
