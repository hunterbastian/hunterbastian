"""Builds the Painterly Cliffs scene in Unreal Engine 5.

In the editor: Tools > Execute Python Script... and pick this file. Keep it next to the
"shaders" folder and painterly_cliffs.glb.

Everything goes in /Game/PainterlyCliffs. Running it again rebuilds that folder's materials and level.
"""
import os

import unreal

HERE = os.path.dirname(os.path.abspath(__file__))
DEST = "/Game/PainterlyCliffs"
LEVEL = DEST + "/PainterlyCliffs"
TAG = "PC_"  # every actor this script places has a label starting with this

# Printed by tools/make_glb.mjs (centimetres and degrees).
SPAWN = (508.0, -5000.0, 1762.0)
SPAWN_YAW = 11.9
LAND_TOP = 3283.0

# name, default, slider min, slider max
PAINT_PARAMETERS = [
    ("BrushSize", 10.0, 2.0, 30.0),
    ("Flatness", 0.006, 0.0005, 0.05),
    ("DetailSize", 1.2, 0.5, 4.0),
    ("DetailThreshold", 0.006, 0.0, 0.05),
    ("LightDetail", 0.85, 0.0, 1.0),
    ("DarkDetail", 1.0, 0.0, 1.0),
    ("Ink", 0.1, 0.0, 1.0),
    ("Saturation", 1.1, 0.0, 2.0),
    ("DebugView", 0.0, 0.0, 3.0),  # 0 painted, 1 paint only, 2 detail mask, 3 original
]

materials = unreal.MaterialEditingLibrary
assets = unreal.EditorAssetLibrary
asset_tools = unreal.AssetToolsHelpers.get_asset_tools()


def new_material(name):
    path = f"{DEST}/{name}"
    if assets.does_asset_exist(path):
        material = assets.load_asset(path)
        materials.delete_all_material_expressions(material)
    else:
        material = asset_tools.create_asset(name, DEST, unreal.Material, unreal.MaterialFactoryNew())
    if not material:
        raise RuntimeError(f"Could not create {path}")
    return material


def node(material, expression_class, x, y, **properties):
    expression = materials.create_material_expression(material, expression_class, x, y)
    for key, value in properties.items():
        expression.set_editor_property(key, value)
    return expression


def connect(source, output, target, pin):
    if not materials.connect_material_expressions(source, output, target, pin):
        raise RuntimeError(f"Could not connect '{output}' of {source.get_name()} to '{pin}' of {target.get_name()}")


def connect_root(source, output, prop):
    if not materials.connect_material_property(source, output, prop):
        raise RuntimeError(f"Could not connect {source.get_name()} to {prop}")


def shader_node(material, shader, output_type, inputs, x, y):
    """A Custom node running shaders/<shader>.hlsl. inputs: list of (pin name, source node, source output)."""
    with open(os.path.join(HERE, "shaders", shader + ".hlsl"), encoding="utf-8") as f:
        code = f.read()
    pins = []
    for name, _, _ in inputs:
        pin = unreal.CustomInput()
        pin.set_editor_property("input_name", name)
        pins.append(pin)
    custom = node(material, unreal.MaterialExpressionCustom, x, y,
                  description=shader, output_type=output_type, inputs=pins, code=code)
    for name, source, output in inputs:
        connect(source, output, custom, name)
    return custom


def finish(material):
    materials.recompile_material(material)
    assets.save_loaded_asset(material)


def build_paint_material():
    material = new_material("M_Painterly")
    material.set_editor_property("material_domain", unreal.MaterialDomain.MD_POST_PROCESS)
    # The enum was renamed in 5.4.
    location = getattr(unreal.BlendableLocation, "BL_SCENE_COLOR_AFTER_TONEMAPPING", None)
    if location is None:
        location = unreal.BlendableLocation.BL_AFTER_TONEMAPPING
    material.set_editor_property("blendable_location", location)

    # Wiring this node in is also what makes Unreal include SceneTextureLookup for the shader.
    scene = node(material, unreal.MaterialExpressionSceneTexture, -900, -200,
                 scene_texture_id=unreal.SceneTextureId.PPI_POST_PROCESS_INPUT0)
    inputs = [("SceneTexture", scene, "Color"), ("InvSize", scene, "InvSize")]
    for i, (name, default, low, high) in enumerate(PAINT_PARAMETERS):
        parameter = node(material, unreal.MaterialExpressionScalarParameter, -900, 40 + i * 90,
                         parameter_name=name, default_value=default, slider_min=low, slider_max=high,
                         group="Painterly", sort_priority=i)
        inputs.append((name, parameter, ""))
    paint = shader_node(material, "Paint", unreal.CustomMaterialOutputType.CMOT_FLOAT3, inputs, -400, 0)
    connect_root(paint, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    finish(material)

    # A material instance, so the settings are live sliders.
    path = f"{DEST}/MI_Painterly"
    if assets.does_asset_exist(path):
        instance = assets.load_asset(path)
    else:
        instance = asset_tools.create_asset("MI_Painterly", DEST, unreal.MaterialInstanceConstant,
                                            unreal.MaterialInstanceConstantFactoryNew())
    materials.set_material_instance_parent(instance, material)
    materials.update_material_instance(instance)
    assets.save_loaded_asset(instance)
    return instance


def split_colour_and_roughness(material, source):
    colour = node(material, unreal.MaterialExpressionComponentMask, -150, -50, r=True, g=True, b=True, a=False)
    rough = node(material, unreal.MaterialExpressionComponentMask, -150, 80, r=False, g=False, b=False, a=True)
    connect(source, "", colour, "")
    connect(source, "", rough, "")
    connect_root(colour, "", unreal.MaterialProperty.MP_BASE_COLOR)
    connect_root(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)


def build_ground_material():
    material = new_material("M_Ground")
    position = node(material, unreal.MaterialExpressionWorldPosition, -800, 0)
    normal = node(material, unreal.MaterialExpressionVertexNormalWS, -800, 150)
    ground = shader_node(material, "Ground", unreal.CustomMaterialOutputType.CMOT_FLOAT4,
                         [("WorldPos", position, ""), ("VertexNormal", normal, "")], -500, 0)
    split_colour_and_roughness(material, ground)
    finish(material)
    return material


def build_sea_material():
    material = new_material("M_Sea")
    material.set_editor_property("tangent_space_normal", False)
    position = node(material, unreal.MaterialExpressionWorldPosition, -800, 0)
    shore = node(material, unreal.MaterialExpressionTextureCoordinate, -800, 120)
    seconds = node(material, unreal.MaterialExpressionTime, -800, 240)
    distance = node(material, unreal.MaterialExpressionPixelDepth, -800, 340)
    colour = shader_node(material, "WaterColor", unreal.CustomMaterialOutputType.CMOT_FLOAT4,
                         [("WorldPos", position, ""), ("Shore", shore, ""), ("Seconds", seconds, ""), ("Dist", distance, "")],
                         -500, 0)
    split_colour_and_roughness(material, colour)
    waves = shader_node(material, "WaterNormal", unreal.CustomMaterialOutputType.CMOT_FLOAT3,
                        [("WorldPos", position, ""), ("Seconds", seconds, ""), ("Dist", distance, "")], -500, 300)
    connect_root(waves, "", unreal.MaterialProperty.MP_NORMAL)
    finish(material)
    return material


def import_meshes():
    folder = DEST + "/Meshes"

    def find():
        found = {}
        if assets.does_directory_exist(folder):
            for path in assets.list_assets(folder, recursive=True):
                asset = assets.load_asset(path)
                if isinstance(asset, unreal.StaticMesh):
                    found["sea" if "sea" in asset.get_name().lower() else "land"] = asset
        return found

    meshes = find()
    if len(meshes) < 2:
        task = unreal.AssetImportTask()
        task.set_editor_property("filename", os.path.join(HERE, "painterly_cliffs.glb"))
        task.set_editor_property("destination_path", folder)
        task.set_editor_property("automated", True)
        task.set_editor_property("replace_existing", True)
        task.set_editor_property("save", True)
        asset_tools.import_asset_tasks([task])
        meshes = find()
    if len(meshes) < 2:
        raise RuntimeError("The model did not import as two meshes (PC_Land and PC_Sea). Look in " + folder)

    # Nanite would simplify the mesh used for collision; at this size it isn't needed.
    mesh_tools = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    for mesh in meshes.values():
        nanite = mesh.get_editor_property("nanite_settings")
        nanite.set_editor_property("enabled", False)
        mesh_tools.set_nanite_settings(mesh, nanite)
    # Walk on the real triangles, not a simplified box.
    body = meshes["land"].get_editor_property("body_setup")
    if body:
        body.set_editor_property("collision_trace_flag", unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
    for mesh in meshes.values():
        assets.save_loaded_asset(mesh)

    top = meshes["land"].get_bounding_box().max.z
    if abs(top - LAND_TOP) > LAND_TOP * 0.05:
        unreal.log_warning(f"Painterly Cliffs: the land is {top:.0f} cm tall instead of {LAND_TOP:.0f}. "
                           "The importer changed its scale or up axis, so the start point will be off.")
    return meshes


def open_level():
    # Opening a level discards unsaved changes in the current one, so offer to save first.
    saving = unreal.EditorLoadingAndSavingUtils
    if saving.get_dirty_map_packages() and not saving.save_dirty_packages_with_dialog(True, True):
        raise RuntimeError("Cancelled, so your open level was left alone.")
    levels = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if assets.does_asset_exist(LEVEL):
        if not levels.load_level(LEVEL):
            raise RuntimeError("Could not open " + LEVEL)
        actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        for actor in actors.get_all_level_actors():
            if actor.get_actor_label().startswith(TAG):
                actors.destroy_actor(actor)
    elif not levels.new_level(LEVEL):
        raise RuntimeError("Could not create " + LEVEL)
    return levels


def build_level(meshes, ground, sea, paint):
    levels = open_level()
    actors = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    zero = unreal.Vector(0.0, 0.0, 0.0)

    def place(what, label, location=zero, rotation=unreal.Rotator()):
        if isinstance(what, unreal.StaticMesh):
            actor = actors.spawn_actor_from_object(what, location, rotation)
        else:
            actor = actors.spawn_actor_from_class(what, location, rotation)
        if not actor:
            raise RuntimeError("Could not place " + label)
        actor.set_actor_label(TAG + label)
        return actor

    for key, material in (("land", ground), ("sea", sea)):
        actor = place(meshes[key], key.capitalize())
        actor.get_component_by_class(unreal.StaticMeshComponent).set_material(0, material)

    # Low sun over the sea, so the water glints when you look out from the cliff.
    sun = place(unreal.DirectionalLight, "Sun", rotation=unreal.Rotator(roll=0.0, pitch=-17.5, yaw=167.3))
    light = sun.get_component_by_class(unreal.DirectionalLightComponent)
    light.set_mobility(unreal.ComponentMobility.MOVABLE)
    light.set_editor_property("intensity", 6.0)
    light.set_editor_property("atmosphere_sun_light", True)

    place(unreal.SkyAtmosphere, "Sky")
    place(unreal.VolumetricCloud, "Clouds")
    sky = place(unreal.SkyLight, "SkyLight").get_component_by_class(unreal.SkyLightComponent)
    sky.set_mobility(unreal.ComponentMobility.MOVABLE)
    sky.set_editor_property("real_time_capture", True)
    fog = place(unreal.ExponentialHeightFog, "Haze").get_component_by_class(unreal.ExponentialHeightFogComponent)
    fog.set_editor_property("fog_density", 0.03)
    fog.set_editor_property("fog_height_falloff", 0.05)

    # The paint effect, applied everywhere.
    volume = place(unreal.PostProcessVolume, "Paint")
    volume.set_editor_property("unbound", True)
    settings = volume.get_editor_property("settings")
    settings.set_editor_property("weighted_blendables",
                                 unreal.WeightedBlendables([unreal.WeightedBlendable(1.0, paint)]))
    settings.set_editor_property("override_motion_blur_amount", True)
    settings.set_editor_property("motion_blur_amount", 0.0)
    volume.set_editor_property("settings", settings)

    x, y, z = SPAWN
    facing = unreal.Rotator(roll=0.0, pitch=0.0, yaw=SPAWN_YAW)
    place(unreal.PlayerStart, "Start", unreal.Vector(x, y, z + 110.0), facing)
    unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).set_level_viewport_camera_info(
        unreal.Vector(x, y, z + 250.0), facing)
    levels.save_current_level()


def main():
    for name in ("painterly_cliffs.glb", "shaders/Paint.hlsl"):
        if not os.path.exists(os.path.join(HERE, name)):
            raise RuntimeError(f"Missing {name}. Keep this script in the painterly-unreal folder.")
    with unreal.ScopedSlowTask(5, "Building Painterly Cliffs") as progress:
        progress.make_dialog(True)
        progress.enter_progress_frame(1, "Importing the cliffs")
        meshes = import_meshes()
        progress.enter_progress_frame(1, "Paint effect")
        paint = build_paint_material()
        progress.enter_progress_frame(1, "Grass and rock")
        ground = build_ground_material()
        progress.enter_progress_frame(1, "Sea")
        sea = build_sea_material()
        progress.enter_progress_frame(1, "Level")
        build_level(meshes, ground, sea, paint)
    unreal.log("Painterly Cliffs is ready. Press Play, or open MI_Painterly to tune the effect.")


main()
