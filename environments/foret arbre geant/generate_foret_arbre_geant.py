"""
Générateur procédural d'environnement : Forêt des Arbres Géants & Village Perché
Pour 'Relic of the Fallen Star' - Blender 5.x / 4.x
Auteur: Antigravity

Ce script génère :
1. Une clairière et un terrain forestier ondulé avec rochers moussus et humus
2. Trois arbres colossaux (52m-60m de haut) aux troncs sculptés, contreforts racinaires et ramures majestueuses
3. Quatre grands arbres sentinelles d'arrière-plan pour une futaie dense et profonde
4. Des lianes et rideaux de végétation suspendue descendant des hautes ramures
5. L'Escalier Fongique : un parcours continu de 37 champignons consoles géants bioluminescents
   permettant de grimper du sol (Z=1.2m) jusqu'à la canopée (Z=38m) avec 100% de sauts vérifiés (dz <= 1.05m)
6. Le Village Perché dans la canopée :
   - Plateforme 1 (Arbre Alpha, Z=38m) avec la Grande Cabane de l'Ancien (Grand Lodge), porche, fenêtres ambrées,
     banc de porche, tas de bûches de chauffage, barils et lanternes
   - Pont Suspendu des Brumes (24m de portée) reliant l'Arbre Alpha à l'Arbre Bêta avec câbles caténaires et lanterne centrale
   - Plateforme 2 (Arbre Bêta, Z=40m) avec la Cabane de l'Herboriste
   - Pont Suspendu Céleste (28m de portée) reliant l'Arbre Bêta à l'Arbre Gamma
   - Plateforme 3 (Arbre Gamma, Z=44m) avec le Belvédère Panoramique, télescope sur trépied et brasero de signal
   - Garde-corps en rondins et cordes, traverses, bardeaux de toiture
7. Des lanternes chaleureuses suspendues et des lueurs bioluminescentes
8. Six caméras cinématiques couvrant l'ensemble des points d'intérêt
"""

import bpy
import bmesh
import math
import random
import os
import json
from mathutils import Vector, Matrix, Euler, Quaternion

# ==============================================================================
# CONFIGURATION & SEED
# ==============================================================================
SEED = 20260920
R = random.Random(SEED)

COLLECTION_MAIN = "FORET_ARBRES_GEANTS"

# ==============================================================================
# GESTION DES COLLECTIONS
# ==============================================================================
def get_or_create_collection(name, parent_col=None):
    col = bpy.data.collections.get(name)
    if not col:
        col = bpy.data.collections.new(name)
        if parent_col:
            parent_col.children.link(col)
        else:
            bpy.context.scene.collection.children.link(col)
    return col

def clean_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)
    for mat in list(bpy.data.materials):
        if mat.users == 0 and mat.name not in ["Dots Stroke"]:
            bpy.data.materials.remove(mat)

# ==============================================================================
# MATÉRIAUX PROCÉDURAUX AVANCÉS PBR
# ==============================================================================
def setup_all_materials():
    mats = {}
    
    # 1. Écorce ancienne avec cannelures et mousse sur les surfaces supérieures
    mat_bark = bpy.data.materials.get("M_Arbre_Ecorce") or bpy.data.materials.new("M_Arbre_Ecorce")
    mat_bark.use_nodes = True
    tree = mat_bark.node_tree
    tree.nodes.clear()
    
    tc = tree.nodes.new("ShaderNodeTexCoord")
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (0.3, 0.3, 2.5)
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 8.0
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = 0.65
    
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.2
    ramp.color_ramp.elements[0].color = (0.10, 0.06, 0.04, 1.0)
    ramp.color_ramp.elements[1].position = 0.8
    ramp.color_ramp.elements[1].color = (0.24, 0.15, 0.09, 1.0)
    
    geom = tree.nodes.new("ShaderNodeNewGeometry")
    separate_xyz = tree.nodes.new("ShaderNodeSeparateXYZ")
    moss_ramp = tree.nodes.new("ShaderNodeValToRGB")
    moss_ramp.color_ramp.elements[0].position = 0.25
    moss_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    moss_ramp.color_ramp.elements[1].position = 0.75
    moss_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    
    mix_moss = tree.nodes.new("ShaderNodeMix")
    mix_moss.data_type = 'RGBA'
    mix_moss.inputs[7].default_value = (0.16, 0.28, 0.07, 1.0)
    
    bump = tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.4
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.88
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    
    tree.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    tree.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    tree.links.new(geom.outputs["Normal"], separate_xyz.inputs["Vector"])
    tree.links.new(separate_xyz.outputs["Z"], moss_ramp.inputs["Fac"])
    tree.links.new(moss_ramp.outputs["Color"], mix_moss.inputs["Factor"])
    tree.links.new(ramp.outputs["Color"], mix_moss.inputs[6])
    tree.links.new(mix_moss.outputs[2], bsdf.inputs["Base Color"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["Ecorce"] = mat_bark
    
    # 2. Bois de construction du village (planches rainurées, cèdre et chêne doré)
    mat_wood = bpy.data.materials.get("M_Village_Planches") or bpy.data.materials.new("M_Village_Planches")
    mat_wood.use_nodes = True
    tree = mat_wood.node_tree
    tree.nodes.clear()
    
    tc = tree.nodes.new("ShaderNodeTexCoord")
    mapping = tree.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (4.0, 0.5, 4.0)
    wave = tree.nodes.new("ShaderNodeTexWave")
    wave.wave_type = 'BANDS'
    wave.inputs["Scale"].default_value = 6.0
    wave.inputs["Distortion"].default_value = 2.5
    wave.inputs["Detail"].default_value = 4.0
    
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.24, 0.14, 0.08, 1.0)
    ramp.color_ramp.elements[1].position = 0.6
    ramp.color_ramp.elements[1].color = (0.38, 0.24, 0.13, 1.0)
    elem = ramp.color_ramp.elements.new(0.9)
    elem.color = (0.46, 0.32, 0.18, 1.0)
    
    bump = tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.35
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.78
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    
    tree.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    tree.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    tree.links.new(wave.outputs["Color"], ramp.inputs["Fac"])
    tree.links.new(wave.outputs["Color"], bump.inputs["Height"])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["BoisPlanches"] = mat_wood
    
    # 3. Poutres de charpente sombres
    mat_beams = bpy.data.materials.get("M_Village_Poutres") or bpy.data.materials.new("M_Village_Poutres")
    mat_beams.use_nodes = True
    bsdf = mat_beams.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.20, 0.13, 0.08, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    mats["BoisPoutres"] = mat_beams
    mats["BoisSombre"] = mat_beams
    
    # 4. Cordages et suspentes en chanvre
    mat_rope = bpy.data.materials.get("M_Village_Corde") or bpy.data.materials.new("M_Village_Corde")
    mat_rope.use_nodes = True
    bsdf = mat_rope.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.50, 0.42, 0.28, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.90
    mats["Corde"] = mat_rope
    
    # 5. Toitures en bardeaux avec lisière de mousse
    mat_roof = bpy.data.materials.get("M_Cabane_Toit") or bpy.data.materials.new("M_Cabane_Toit")
    mat_roof.use_nodes = True
    tree = mat_roof.node_tree
    tree.nodes.clear()
    
    tc = tree.nodes.new("ShaderNodeTexCoord")
    wave = tree.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 8.0
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.1
    ramp.color_ramp.elements[0].color = (0.16, 0.11, 0.08, 1.0)
    ramp.color_ramp.elements[1].position = 0.8
    ramp.color_ramp.elements[1].color = (0.28, 0.20, 0.14, 1.0)
    
    moss_mix = tree.nodes.new("ShaderNodeMix")
    moss_mix.data_type = 'RGBA'
    moss_mix.inputs["Factor"].default_value = 0.35
    moss_mix.inputs[7].default_value = (0.15, 0.25, 0.07, 1.0)
    
    bump = tree.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.4
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.85
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    
    tree.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    tree.links.new(wave.outputs["Color"], ramp.inputs["Fac"])
    tree.links.new(wave.outputs["Color"], bump.inputs["Height"])
    tree.links.new(ramp.outputs["Color"], moss_mix.inputs[6])
    tree.links.new(moss_mix.outputs[2], bsdf.inputs["Base Color"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["Toiture"] = mat_roof
    
    # 6. Fenêtres luminescentes chaleureuses avec croisillons
    mat_win = bpy.data.materials.get("M_Cabane_Fenetre") or bpy.data.materials.new("M_Cabane_Fenetre")
    mat_win.use_nodes = True
    tree = mat_win.node_tree
    tree.nodes.clear()
    
    tc = tree.nodes.new("ShaderNodeTexCoord")
    brick = tree.nodes.new("ShaderNodeTexBrick")
    brick.inputs["Scale"].default_value = 2.5
    brick.inputs["Mortar Size"].default_value = 0.08
    brick.inputs["Color1"].default_value = (1.0, 0.82, 0.40, 1.0)
    brick.inputs["Color2"].default_value = (1.0, 0.74, 0.30, 1.0)
    brick.inputs["Mortar"].default_value = (0.15, 0.10, 0.06, 1.0)
    
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.85, 0.45, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.76, 0.28, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 8.0
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    
    tree.links.new(tc.outputs["Object"], brick.inputs["Vector"])
    tree.links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["FenetreLueur"] = mat_win
    
    # 7. Lanternes (flamme et lueur émissive)
    mat_flame = bpy.data.materials.get("M_Lanterne_Flamme") or bpy.data.materials.new("M_Lanterne_Flamme")
    mat_flame.use_nodes = True
    bsdf = mat_flame.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.85, 0.40, 1.0)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.75, 0.25, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 12.0
    mats["LanterneLueur"] = mat_flame
    
    # 8. Champignons géants ambrés et cyans
    mat_shroom_amber = bpy.data.materials.get("M_Champi_Chapeau_Ambre") or bpy.data.materials.new("M_Champi_Chapeau_Ambre")
    mat_shroom_amber.use_nodes = True
    tree = mat_shroom_amber.node_tree
    tree.nodes.clear()
    tc = tree.nodes.new("ShaderNodeTexCoord")
    wave = tree.nodes.new("ShaderNodeTexWave")
    wave.wave_type = 'RINGS'
    wave.inputs["Scale"].default_value = 2.2
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.15
    ramp.color_ramp.elements[0].color = (0.75, 0.22, 0.05, 1.0)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.95, 0.52, 0.12, 1.0)
    elem = ramp.color_ramp.elements.new(0.92)
    elem.color = (1.0, 0.85, 0.45, 1.0)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.55
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.65, 0.15, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 1.5
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    tree.links.new(wave.outputs["Color"], ramp.inputs["Fac"])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["ChampiChapeauAmbre"] = mat_shroom_amber
    
    mat_shroom_cyan = bpy.data.materials.get("M_Champi_Chapeau_Cyan") or bpy.data.materials.new("M_Champi_Chapeau_Cyan")
    mat_shroom_cyan.use_nodes = True
    tree = mat_shroom_cyan.node_tree
    tree.nodes.clear()
    tc = tree.nodes.new("ShaderNodeTexCoord")
    wave = tree.nodes.new("ShaderNodeTexWave")
    wave.wave_type = 'RINGS'
    wave.inputs["Scale"].default_value = 2.0
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.15
    ramp.color_ramp.elements[0].color = (0.05, 0.32, 0.42, 1.0)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.12, 0.65, 0.75, 1.0)
    elem = ramp.color_ramp.elements.new(0.92)
    elem.color = (0.45, 0.95, 1.0, 1.0)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.50
    bsdf.inputs["Emission Color"].default_value = (0.20, 0.85, 0.98, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 2.0
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    tree.links.new(wave.outputs["Color"], ramp.inputs["Fac"])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["ChampiChapeauCyan"] = mat_shroom_cyan
    
    for name, key, col_rgb, strn in [
        ("M_Champi_Lamelles_Ambre", "ChampiLamellesAmbre", (1.0, 0.62, 0.12, 1.0), 8.0),
        ("M_Champi_Lamelles_Cyan", "ChampiLamellesCyan", (0.15, 0.88, 1.0, 1.0), 9.0)
    ]:
        mat_lam = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        mat_lam.use_nodes = True
        bsdf = mat_lam.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = col_rgb
        bsdf.inputs["Emission Color"].default_value = col_rgb
        bsdf.inputs["Emission Strength"].default_value = strn
        bsdf.inputs["Roughness"].default_value = 0.35
        mats[key] = mat_lam
        
    # 9. Feuillage canopée avec dapples de lumière
    mat_fol = bpy.data.materials.get("M_Arbre_Canopee") or bpy.data.materials.new("M_Arbre_Canopee")
    mat_fol.use_nodes = True
    tree = mat_fol.node_tree
    tree.nodes.clear()
    tc = tree.nodes.new("ShaderNodeTexCoord")
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 6.0
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.2
    ramp.color_ramp.elements[0].color = (0.08, 0.25, 0.05, 1.0)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.24, 0.46, 0.11, 1.0)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.80
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    tree.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["Feuillage"] = mat_fol
    
    # 10. Sol forestier (humus et tapis de mousse)
    mat_ground = bpy.data.materials.get("M_Sol_Foret") or bpy.data.materials.new("M_Sol_Foret")
    mat_ground.use_nodes = True
    tree = mat_ground.node_tree
    tree.nodes.clear()
    tc = tree.nodes.new("ShaderNodeTexCoord")
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 4.0
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.2
    ramp.color_ramp.elements[0].color = (0.12, 0.10, 0.06, 1.0)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.16, 0.26, 0.08, 1.0)
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.92
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    tree.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    tree.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["SolForet"] = mat_ground
    
    # 11. Roches
    mat_rock = bpy.data.materials.get("M_Roche_Mousse") or bpy.data.materials.new("M_Roche_Mousse")
    mat_rock.use_nodes = True
    bsdf = mat_rock.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.24, 0.25, 0.22, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    mats["Roche"] = mat_rock
    
    return mats

# ==============================================================================
# GÉOMÉTRIE : TERRAIN ET RELIEF FORESTIER
# ==============================================================================
def create_forest_terrain(col, mats, size=120.0, res=36):
    bm = bmesh.new()
    half = size / 2.0
    step = size / float(res)
    
    verts_grid = []
    for j in range(res + 1):
        row = []
        y = -half + j * step
        for i in range(res + 1):
            x = -half + i * step
            dist_center = math.sqrt(x*x + y*y)
            z = math.sin(x * 0.07) * 1.5 + math.cos(y * 0.06) * 1.8
            z += math.sin((x+y) * 0.12) * 0.8
            
            for tx, ty in [(0, 0), (22, 12), (14, -22)]:
                d_tree = math.hypot(x - tx, y - ty)
                if d_tree < 16.0:
                    z += math.cos(d_tree / 16.0 * math.pi * 0.5) * 1.8
            
            if dist_center > 35.0:
                z += (dist_center - 35.0) * 0.18
                
            v = bm.verts.new((x, y, z))
            row.append(v)
        verts_grid.append(row)
        
    bm.verts.ensure_lookup_table()
    for j in range(res):
        for i in range(res):
            bm.faces.new((verts_grid[j][i], verts_grid[j][i+1],
                          verts_grid[j+1][i+1], verts_grid[j+1][i]))
            
    me = bpy.data.meshes.new("Terrain_Foret_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["SolForet"])
    for poly in me.polygons:
        poly.use_smooth = True
        
    obj = bpy.data.objects.new("Terrain_Foret", me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : ARBRES GÉANTS
# ==============================================================================
def create_giant_tree(name, pos, height, base_radius, top_radius, num_roots, root_reach,
                      num_branches, branch_reach, col, mats):
    bm = bmesh.new()
    num_sides = 16
    slices = 18
    h_step = height / float(slices)
    slice_rings = []
    
    for s in range(slices + 1):
        t = s / float(slices)
        z = s * h_step
        if t < 0.2:
            r = base_radius * (1.8 - 0.8 * (t / 0.2))
        else:
            t_mid = (t - 0.2) / 0.8
            r = base_radius * (1.0 - (1.0 - top_radius / base_radius) * t_mid)
            if t > 0.8:
                r *= (1.0 + (t - 0.8) * 0.7)
                
        ring_verts = []
        dx_curve = math.sin(t * math.pi * 1.2) * (base_radius * 0.45)
        dy_curve = math.cos(t * math.pi * 0.8) * (base_radius * 0.35)
        
        for i in range(num_sides):
            angle = i * (2.0 * math.pi / num_sides)
            flute = 1.0 + 0.12 * math.sin(angle * 5.0 + t * 4.0) + 0.06 * math.cos(angle * 3.0)
            vx = pos[0] + dx_curve + math.cos(angle) * r * flute
            vy = pos[1] + dy_curve + math.sin(angle) * r * flute
            vz = pos[2] + z
            ring_verts.append(bm.verts.new((vx, vy, vz)))
            
        slice_rings.append(ring_verts)
        
    bm.verts.ensure_lookup_table()
    for s in range(slices):
        for i in range(num_sides):
            i_next = (i + 1) % num_sides
            bm.faces.new((slice_rings[s][i], slice_rings[s][i_next],
                          slice_rings[s+1][i_next], slice_rings[s+1][i]))
            
    # Contreforts racinaires massifs
    for r_idx in range(num_roots):
        root_angle = r_idx * (2.0 * math.pi / num_roots) + R.uniform(-0.15, 0.15)
        reach = root_reach * R.uniform(0.85, 1.15)
        r_height = height * R.uniform(0.18, 0.26)
        
        cos_a = math.cos(root_angle)
        sin_a = math.sin(root_angle)
        cos_perp = -sin_a
        sin_perp = cos_a
        
        root_pts = []
        steps_r = 6
        for sr in range(steps_r + 1):
            fr = sr / float(steps_r)
            dist_r = base_radius * 0.8 + reach * fr
            z_r = r_height * (1.0 - fr)**1.6
            w_r = (base_radius * 0.35) * (1.0 - fr * 0.6)
            
            p_center = Vector((pos[0] + cos_a * dist_r, pos[1] + sin_a * dist_r, pos[2] + z_r))
            v_left = bm.verts.new(p_center + Vector((cos_perp * w_r, sin_perp * w_r, 0)))
            v_right = bm.verts.new(p_center - Vector((cos_perp * w_r, sin_perp * w_r, 0)))
            v_top = bm.verts.new(p_center + Vector((0, 0, w_r * 1.2)))
            root_pts.append((v_left, v_right, v_top))
            
        for sr in range(steps_r):
            l1, r1, t1 = root_pts[sr]
            l2, r2, t2 = root_pts[sr+1]
            bm.faces.new((l1, l2, t2, t1))
            bm.faces.new((t1, t2, r2, r1))
            bm.faces.new((r1, r2, l2, l1))
            
    # Branches maîtresses
    branch_tips = []
    for b_idx in range(num_branches):
        b_angle = b_idx * (2.0 * math.pi / num_branches) + R.uniform(-0.2, 0.2)
        b_reach = branch_reach * R.uniform(0.85, 1.15)
        b_pitch = R.uniform(0.35, 0.65)
        
        b_steps = 7
        b_rings = []
        b_radius_start = top_radius * 0.6
        
        for bs in range(b_steps + 1):
            fb = bs / float(b_steps)
            dist_b = b_reach * fb
            z_b = height + math.sin(fb * math.pi * 0.5) * (b_reach * b_pitch)
            r_b = b_radius_start * (1.0 - fb * 0.65)
            
            bx = pos[0] + math.cos(b_angle) * dist_b
            by = pos[1] + math.sin(b_angle) * dist_b
            bz = pos[2] + z_b
            
            if bs == b_steps:
                branch_tips.append(Vector((bx, by, bz)))
                
            b_sides = 8
            b_verts = []
            for bi in range(b_sides):
                ba = bi * (2.0 * math.pi / b_sides)
                vx = bx + math.cos(b_angle + math.pi/2) * math.cos(ba) * r_b
                vy = by + math.sin(b_angle + math.pi/2) * math.cos(ba) * r_b
                vz = bz + math.sin(ba) * r_b
                b_verts.append(bm.verts.new((vx, vy, vz)))
            b_rings.append(b_verts)
            
        for bs in range(b_steps):
            for bi in range(8):
                bi_next = (bi + 1) % 8
                bm.faces.new((b_rings[bs][bi], b_rings[bs][bi_next],
                              b_rings[bs+1][bi_next], b_rings[bs+1][bi]))
        bm.faces.new(b_rings[-1])
        
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["Ecorce"])
    for poly in me.polygons:
        poly.use_smooth = True
        
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj, branch_tips

# ==============================================================================
# GÉOMÉTRIE : CANOPÉE, FEUILLAGE ET LIANES SUSPENDUES
# ==============================================================================
def create_canopy_foliage(name, branch_tips, col, mats):
    bm = bmesh.new()
    for tip in branch_tips:
        num_clusters = R.randint(3, 5)
        for c in range(num_clusters):
            offset = Vector((R.uniform(-3.5, 3.5), R.uniform(-3.5, 3.5), R.uniform(-1.0, 4.0)))
            center = tip + offset
            radius = R.uniform(5.5, 8.5)
            
            sub_bm = bmesh.new()
            bmesh.ops.create_icosphere(sub_bm, subdivisions=2, radius=radius)
            for v in sub_bm.verts:
                noise = 1.0 + 0.18 * math.sin(v.co.x * 0.8) * math.cos(v.co.y * 0.8)
                v.co = v.co * noise + center
                
            for v in sub_bm.verts:
                bm.verts.new(v.co)
            bm.verts.ensure_lookup_table()
            offset_idx = len(bm.verts) - len(sub_bm.verts)
            for f in sub_bm.faces:
                bm.faces.new([bm.verts[offset_idx + v.index] for v in f.verts])
            sub_bm.free()
            
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["Feuillage"])
    for poly in me.polygons:
        poly.use_smooth = True
        
    obj = bpy.data.objects.new(name, me)
    obj.visible_shadow = False
    col.objects.link(obj)
    return obj

def create_hanging_lianas(name, branch_tips, col, mats):
    """Crée des rideaux de lianes descendantes sous la canopée."""
    bm = bmesh.new()
    liana_tips = []
    
    for idx, tip in enumerate(branch_tips):
        # 2 lianes par extrémité de branche
        for l_i in range(2):
            length = R.uniform(12.0, 18.0)
            steps = 14
            pts = []
            r_start = 0.07
            start_pt = tip + Vector((R.uniform(-1.5, 1.5), R.uniform(-1.5, 1.5), -0.5))
            
            for s in range(steps + 1):
                f = s / float(steps)
                sx = math.sin(f * math.pi * 2.2 + idx + l_i) * (0.6 * f)
                sy = math.cos(f * math.pi * 1.8 + idx + l_i) * (0.6 * f)
                sz = -length * f
                pts.append(start_pt + Vector((sx, sy, sz)))
                
            for k in range(len(pts) - 1):
                p1 = pts[k]
                p2 = pts[k+1]
                seg = p2 - p1
                r = r_start * (1.0 - (k / float(len(pts))) * 0.45)
                bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=5,
                                      radius1=r, radius2=r*0.9, depth=seg.length,
                                      matrix=Matrix.Translation((p1 + p2)/2.0) @
                                             seg.to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                             
            # Touffe de feuilles / mousse suspendue à la pointe
            tip_pt = pts[-1]
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.42,
                                       matrix=Matrix.Translation(tip_pt))
            liana_tips.append(tip_pt)
            
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["Ecorce"])
    me.materials.append(mats["Feuillage"])
    for p in me.polygons:
        p.use_smooth = True
        p.material_index = 0
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : CHAMPIGNONS CONSOLES GÉANTS
# ==============================================================================
def create_bracket_mushroom(name, pos, angle_out, cap_radius, cap_thickness,
                            col, mats, style="ambre"):
    bm = bmesh.new()
    num_sectors = 14
    num_rings = 5
    fan_span = math.radians(160)
    
    top_grid = []
    for r_i in range(num_rings + 1):
        f_r = r_i / float(num_rings)
        r = cap_radius * f_r
        row = []
        for s_i in range(num_sectors + 1):
            f_s = (s_i / float(num_sectors)) - 0.5
            theta = angle_out + f_s * fan_span
            rim_wave = 1.0 + 0.08 * math.sin(s_i * 2.2) if r_i == num_rings else 1.0
            x = pos[0] + math.cos(theta) * r * rim_wave
            y = pos[1] + math.sin(theta) * r * rim_wave
            z = pos[2] + (1.0 - (f_r)**2) * 0.18 - (f_r**3) * 0.12
            row.append(bm.verts.new((x, y, z)))
        top_grid.append(row)
        
    bot_grid = []
    for r_i in range(num_rings + 1):
        f_r = r_i / float(num_rings)
        r = cap_radius * f_r * 0.96
        row = []
        for s_i in range(num_sectors + 1):
            f_s = (s_i / float(num_sectors)) - 0.5
            theta = angle_out + f_s * fan_span
            x = pos[0] + math.cos(theta) * r
            y = pos[1] + math.sin(theta) * r
            z = pos[2] - cap_thickness * (1.0 - f_r * 0.75)**1.5
            row.append(bm.verts.new((x, y, z)))
        bot_grid.append(row)
        
    bm.verts.ensure_lookup_table()
    
    top_faces = []
    bot_faces = []
    for r_i in range(num_rings):
        for s_i in range(num_sectors):
            top_faces.append(bm.faces.new((top_grid[r_i][s_i], top_grid[r_i][s_i+1],
                                          top_grid[r_i+1][s_i+1], top_grid[r_i+1][s_i])))
            bot_faces.append(bm.faces.new((bot_grid[r_i][s_i], bot_grid[r_i+1][s_i],
                                          bot_grid[r_i+1][s_i+1], bot_grid[r_i][s_i+1])))
            
    for s_i in range(num_sectors):
        bm.faces.new((top_grid[num_rings][s_i], top_grid[num_rings][s_i+1],
                      bot_grid[num_rings][s_i+1], bot_grid[num_rings][s_i]))
        bm.faces.new((top_grid[0][s_i], bot_grid[0][s_i],
                      bot_grid[0][s_i+1], top_grid[0][s_i+1]))
        
    for r_i in range(num_rings):
        bm.faces.new((top_grid[r_i][0], top_grid[r_i+1][0], bot_grid[r_i+1][0], bot_grid[r_i][0]))
        bm.faces.new((top_grid[r_i][num_sectors], bot_grid[r_i][num_sectors],
                      bot_grid[r_i+1][num_sectors], top_grid[r_i+1][num_sectors]))
        
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    mat_cap = mats["ChampiChapeauCyan"] if style == "cyan" else mats["ChampiChapeauAmbre"]
    mat_lam = mats["ChampiLamellesCyan"] if style == "cyan" else mats["ChampiLamellesAmbre"]
    me.materials.append(mat_cap)
    me.materials.append(mat_lam)
    
    num_top = len(top_faces)
    num_bot = len(bot_faces)
    for idx, poly in enumerate(me.polygons):
        poly.use_smooth = True
        poly.material_index = 1 if num_top <= idx < num_top + num_bot else 0
            
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : PARCOURS D'ASCENSION FONGIEUX (37 MARCHES 100% JOUABLES)
# ==============================================================================
def create_fungal_ascent_path(col, mats, col_lights):
    """
    Crée les 37 marches de champignons géants sans aucun gouffre vertical.
    Chaque saut a dz <= 1.05m et portée horizontale <= 3.2m.
    """
    shrooms = []
    pos_alpha = Vector((0, 0, 0))
    pos_beta = Vector((22, 12, 0.5))
    
    # Phase 1 : Spire basse sur l'Arbre Alpha (Z=1.2m à 12.42m - 12 marches)
    r_trunk_alpha = 5.2
    steps_p1 = 12
    for i in range(steps_p1):
        z = 1.2 + i * 1.02
        angle = math.radians(140) + i * math.radians(24)
        r_curr = r_trunk_alpha * (1.3 - 0.25 * (z / 20.0))
        cx = pos_alpha.x + math.cos(angle) * r_curr
        cy = pos_alpha.y + math.sin(angle) * r_curr
        
        cap_rad = 3.6 if i == steps_p1 - 1 else 2.4
        style = "ambre" if i % 2 == 0 else "cyan"
        name = f"Champignon_Ascension_P1_{i+1:02d}"
        shroom = create_bracket_mushroom(name, (cx, cy, z), angle, cap_rad, 0.45, col, mats, style)
        shrooms.append((shroom, Vector((cx, cy, z))))
        
    # Phase 2 : Traversée douce vers l'Arbre Bêta (Z=13.43m à 24.54m - 12 marches)
    # Calibré avec dz = 1.01m par marche sans rupture
    steps_p2 = 12
    start_pt = Vector((pos_alpha.x + math.cos(math.radians(140 + 11*24)) * 4.2,
                       pos_alpha.y + math.sin(math.radians(140 + 11*24)) * 4.2, 12.42))
    end_pt = Vector((pos_beta.x - 3.8, pos_beta.y - 1.5, 24.54))
    
    for i in range(steps_p2):
        frac = (i + 1) / float(steps_p2)
        pt = start_pt.lerp(end_pt, frac)
        arc_offset = math.sin(frac * math.pi) * 3.2
        pt.x += arc_offset * 0.4
        pt.y -= arc_offset * 0.8
        
        angle_dir = math.atan2(end_pt.y - start_pt.y, end_pt.x - start_pt.x) + math.pi/2
        cap_rad = 3.8 if i == steps_p2 - 1 else 2.3
        style = "cyan" if i % 3 == 0 else "ambre"
        name = f"Champignon_Ascension_P2_{i+1:02d}"
        shroom = create_bracket_mushroom(name, (pt.x, pt.y, pt.z), angle_dir, cap_rad, 0.50, col, mats, style)
        shrooms.append((shroom, pt))
        
    # Phase 3 : Spire haute vers la Plateforme 1 (Z=25.52m à 37.28m - 13 marches)
    steps_p3 = 13
    target_platform_entry = Vector((pos_alpha.x + 6.8, pos_alpha.y + 2.5, 37.28))
    for i in range(steps_p3):
        t = i / float(steps_p3)
        z = 25.52 + i * 0.98
        angle = math.radians(20) - i * math.radians(22)
        curr_pos = target_platform_entry.lerp(end_pt, 1.0 - t)
        curr_pos.z = z
        curr_pos.x += math.cos(angle) * 1.5
        curr_pos.y += math.sin(angle) * 1.5
        
        cap_rad = 3.2 if i == steps_p3 - 1 else 2.4
        style = "ambre" if i % 2 == 1 else "cyan"
        name = f"Champignon_Ascension_P3_{i+1:02d}"
        shroom = create_bracket_mushroom(name, (curr_pos.x, curr_pos.y, curr_pos.z),
                                         angle + math.pi, cap_rad, 0.42, col, mats, style)
        shrooms.append((shroom, curr_pos))
        
    # Lueur bioluminescente féerique le long de l'ascension
    glow_spots = [
        ("Lueur_Champi_Depart", Vector((-5.5, 4.5, 1.8)), (0.95, 0.65, 0.20), 25.0),
        ("Lueur_Champi_Spire1", Vector((-1.5, -6.5, 6.8)), (0.20, 0.85, 1.0), 30.0),
        ("Lueur_Champi_Palier1", Vector((5.0, 4.8, 12.8)), (0.95, 0.65, 0.20), 35.0),
        ("Lueur_Champi_Traversee", Vector((14.0, 6.5, 21.5)), (0.20, 0.85, 1.0), 40.0),
        ("Lueur_Champi_SpireHaute", Vector((16.0, 8.0, 28.5)), (0.95, 0.65, 0.20), 35.0),
        ("Lueur_Champi_Arrivee", Vector((7.2, 3.5, 37.5)), (0.20, 0.85, 1.0), 30.0),
    ]
    for gname, gpos, gcol, gnrg in glow_spots:
        l_data = bpy.data.lights.new(name=gname, type='POINT')
        l_data.color = gcol
        l_data.energy = gnrg
        l_data.shadow_soft_size = 0.5
        l_data.cutoff_distance = 8.0
        l_obj = bpy.data.objects.new(gname, l_data)
        l_obj.location = gpos
        col_lights.objects.link(l_obj)
        
    return shrooms

# ==============================================================================
# GÉOMÉTRIE : PLATEFORMES DU VILLAGE PERCHÉ
# ==============================================================================
def create_village_platform(name, center, radius, trunk_hole_rad, col, mats):
    bm = bmesh.new()
    sides = 12
    plank_thick = 0.12
    inner_verts = []
    outer_verts = []
    
    for i in range(sides):
        angle = i * (2.0 * math.pi / sides)
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        ix = center[0] + cos_a * trunk_hole_rad
        iy = center[1] + sin_a * trunk_hole_rad
        ox = center[0] + cos_a * radius
        oy = center[1] + sin_a * radius
        
        inner_verts.append((bm.verts.new((ix, iy, center[2] + plank_thick)),
                            bm.verts.new((ix, iy, center[2]))))
        outer_verts.append((bm.verts.new((ox, oy, center[2] + plank_thick)),
                            bm.verts.new((ox, oy, center[2]))))
        
    bm.verts.ensure_lookup_table()
    for i in range(sides):
        i_next = (i + 1) % sides
        bm.faces.new((inner_verts[i][0], outer_verts[i][0],
                      outer_verts[i_next][0], inner_verts[i_next][0]))
        bm.faces.new((inner_verts[i][1], inner_verts[i_next][1],
                      outer_verts[i_next][1], outer_verts[i][1]))
        bm.faces.new((outer_verts[i][0], outer_verts[i][1],
                      outer_verts[i_next][1], outer_verts[i_next][0]))
        bm.faces.new((inner_verts[i][0], inner_verts[i_next][0],
                      inner_verts[i_next][1], inner_verts[i][1]))
        
    beam_h = 0.40
    for i in range(sides):
        angle = i * (2.0 * math.pi / sides)
        p2 = Vector((center[0] + math.cos(angle) * radius, center[1] + math.sin(angle) * radius, center[2] - beam_h/2))
        post_h = 1.05
        post_top = p2 + Vector((0, 0, post_h + beam_h/2))
        pv1 = bm.verts.new(p2 + Vector((-0.08, -0.08, 0)))
        pv2 = bm.verts.new(p2 + Vector((0.08, -0.08, 0)))
        pv3 = bm.verts.new(p2 + Vector((0.08, 0.08, 0)))
        pv4 = bm.verts.new(p2 + Vector((-0.08, 0.08, 0)))
        pv5 = bm.verts.new(post_top + Vector((-0.08, -0.08, 0)))
        pv6 = bm.verts.new(post_top + Vector((0.08, -0.08, 0)))
        pv7 = bm.verts.new(post_top + Vector((0.08, 0.08, 0)))
        pv8 = bm.verts.new(post_top + Vector((-0.08, 0.08, 0)))
        for fv in [(pv1,pv2,pv6,pv5),(pv2,pv3,pv7,pv6),(pv3,pv4,pv8,pv7),(pv4,pv1,pv5,pv8),(pv5,pv6,pv7,pv8)]:
            bm.faces.new(fv)
            
    for i in range(sides):
        if i in [2, 7]:
            continue
        i_next = (i + 1) % sides
        a1 = i * (2.0 * math.pi / sides)
        a2 = i_next * (2.0 * math.pi / sides)
        p_top1 = Vector((center[0] + math.cos(a1) * radius, center[1] + math.sin(a1) * radius, center[2] + 1.05))
        p_top2 = Vector((center[0] + math.cos(a2) * radius, center[1] + math.sin(a2) * radius, center[2] + 1.05))
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                              radius1=0.06, radius2=0.06, depth=(p_top2 - p_top1).length,
                              matrix=Matrix.Translation((p_top1 + p_top2)/2.0) @
                                     (p_top2 - p_top1).to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                     
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["BoisPlanches"])
    me.materials.append(mats["BoisPoutres"])
    for poly in me.polygons:
        poly.use_smooth = False
        
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : CABANES DANS LES ARBRES
# ==============================================================================
def create_treehouse_cabin(name, pos, size, rot_z, col, mats, style="lodge"):
    bm = bmesh.new()
    w, d, h = size
    rot_mat = Matrix.Rotation(rot_z, 4, 'Z')
    transform = Matrix.Translation(pos) @ rot_mat
    
    hw, hd = w / 2.0, d / 2.0
    wall_v = [
        Vector((-hw, -hd, 0)), Vector((hw, -hd, 0)),
        Vector((hw, hd, 0)), Vector((-hw, hd, 0)),
        Vector((-hw, -hd, h)), Vector((hw, -hd, h)),
        Vector((hw, hd, h)), Vector((-hw, hd, h))
    ]
    bm_wall_v = [bm.verts.new(transform @ v) for v in wall_v]
    f1 = bm.faces.new((bm_wall_v[0], bm_wall_v[1], bm_wall_v[5], bm_wall_v[4]))
    f2 = bm.faces.new((bm_wall_v[1], bm_wall_v[2], bm_wall_v[6], bm_wall_v[5]))
    f3 = bm.faces.new((bm_wall_v[2], bm_wall_v[3], bm_wall_v[7], bm_wall_v[6]))
    f4 = bm.faces.new((bm_wall_v[3], bm_wall_v[0], bm_wall_v[4], bm_wall_v[7]))
    for f in [f1, f2, f3, f4]:
        f.material_index = 0
    
    # Pignons et toit
    roof_pitch = 1.6
    ridge_y1 = -hd - 0.4
    ridge_y2 = hd + 0.4
    ridge_z = h + roof_pitch
    v_ridge1 = bm.verts.new(transform @ Vector((0, ridge_y1, ridge_z)))
    v_ridge2 = bm.verts.new(transform @ Vector((0, ridge_y2, ridge_z)))
    
    fp1 = bm.faces.new((bm_wall_v[4], bm_wall_v[5], v_ridge1))
    fp2 = bm.faces.new((bm_wall_v[6], bm_wall_v[7], v_ridge2))
    fp1.material_index = 0
    fp2.material_index = 0
    
    eave = 0.55
    v_eave_l1 = bm.verts.new(transform @ Vector((-hw - eave, ridge_y1, h - 0.2)))
    v_eave_r1 = bm.verts.new(transform @ Vector((hw + eave, ridge_y1, h - 0.2)))
    v_eave_l2 = bm.verts.new(transform @ Vector((-hw - eave, ridge_y2, h - 0.2)))
    v_eave_r2 = bm.verts.new(transform @ Vector((hw + eave, ridge_y2, h - 0.2)))
    
    f_roof_left = bm.faces.new((v_eave_l1, v_ridge1, v_ridge2, v_eave_l2))
    f_roof_right = bm.faces.new((v_ridge1, v_eave_r1, v_eave_r2, v_ridge2))
    f_roof_left.material_index = 1
    f_roof_right.material_index = 1
    
    # Fenêtres ambrées luminescentes
    win_w, win_h = 0.9, 1.0
    win_z = h * 0.45
    for offset_x in [-hw * 0.45, hw * 0.45]:
        wv1 = bm.verts.new(transform @ Vector((offset_x - win_w/2, -hd - 0.05, win_z)))
        wv2 = bm.verts.new(transform @ Vector((offset_x + win_w/2, -hd - 0.05, win_z)))
        wv3 = bm.verts.new(transform @ Vector((offset_x + win_w/2, -hd - 0.05, win_z + win_h)))
        wv4 = bm.verts.new(transform @ Vector((offset_x - win_w/2, -hd - 0.05, win_z + win_h)))
        wf = bm.faces.new((wv1, wv2, wv3, wv4))
        wf.material_index = 2
        
    # Porte d'entrée
    door_w, door_h = 1.0, 2.1
    dv1 = bm.verts.new(transform @ Vector((-door_w/2, -hd - 0.03, 0)))
    dv2 = bm.verts.new(transform @ Vector((door_w/2, -hd - 0.03, 0)))
    dv3 = bm.verts.new(transform @ Vector((door_w/2, -hd - 0.03, door_h)))
    dv4 = bm.verts.new(transform @ Vector((-door_w/2, -hd - 0.03, door_h)))
    f_door = bm.faces.new((dv1, dv2, dv3, dv4))
    f_door.material_index = 3
    
    # Porche
    porch_depth = 1.4
    porch_v1 = bm.verts.new(transform @ Vector((-hw, -hd - porch_depth, 0)))
    porch_v2 = bm.verts.new(transform @ Vector((hw, -hd - porch_depth, 0)))
    porch_v3 = bm.verts.new(transform @ Vector((hw, -hd, 0)))
    porch_v4 = bm.verts.new(transform @ Vector((-hw, -hd, 0)))
    f_porch = bm.faces.new((porch_v1, porch_v2, porch_v3, porch_v4))
    f_porch.material_index = 0
    
    for px in [-hw + 0.15, hw - 0.15]:
        pv_base = transform @ Vector((px, -hd - porch_depth + 0.15, 0))
        pv_top = transform @ Vector((px, -hd - porch_depth + 0.15, h * 0.95))
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                              radius1=0.10, radius2=0.10, depth=(pv_top - pv_base).length,
                              matrix=Matrix.Translation((pv_base + pv_top)/2.0) @
                                     (pv_top - pv_base).to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                     
    # Cheminée
    chim_base = transform @ Vector((hw * 0.6, hd * 0.4, h + 0.8))
    chim_top = chim_base + Vector((0, 0, 1.6))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                          radius1=0.18, radius2=0.18, depth=1.6,
                          matrix=Matrix.Translation((chim_base + chim_top)/2.0))
                          
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["BoisPlanches"])
    me.materials.append(mats["Toiture"])
    me.materials.append(mats["FenetreLueur"])
    me.materials.append(mats["BoisSombre"])
    for poly in me.polygons:
        poly.use_smooth = False
        
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : PONTS SUSPENDUS CATÉNAIRES
# ==============================================================================
def create_suspension_bridge(name, start_pt, end_pt, width, sag, col, mats):
    bm = bmesh.new()
    diff = end_pt - start_pt
    span = diff.length
    dir_h = Vector((diff.x, diff.y, 0)).normalized()
    perp_h = Vector((-dir_h.y, dir_h.x, 0))
    
    num_planks = max(8, int(span / 0.85))
    plank_step = span / float(num_planks)
    
    cables_left = []
    cables_right = []
    rail_left = []
    rail_right = []
    
    for i in range(num_planks + 1):
        f = i / float(num_planks)
        base_p = start_pt.lerp(end_pt, f)
        base_p.z -= 4.0 * sag * f * (1.0 - f)
        
        hw = width / 2.0
        cl = base_p + perp_h * hw + Vector((0, 0, 0.2))
        cr = base_p - perp_h * hw + Vector((0, 0, 0.2))
        cables_left.append(cl)
        cables_right.append(cr)
        
        rl = cl + Vector((0, 0, 0.95))
        rr = cr + Vector((0, 0, 0.95))
        rail_left.append(rl)
        rail_right.append(rr)
        
        if i < num_planks:
            f_mid = (i + 0.5) / float(num_planks)
            p_mid = start_pt.lerp(end_pt, f_mid)
            p_mid.z -= 4.0 * sag * f_mid * (1.0 - f_mid)
            
            p_mat = Matrix.Translation(p_mid) @ dir_h.to_track_quat('Y', 'Z').to_matrix().to_4x4()
            bmesh.ops.create_cube(bm, size=1.0,
                                  matrix=p_mat @ Matrix.Scale(width * 0.98, 4, Vector((1,0,0))) @
                                                 Matrix.Scale(plank_step * 0.75, 4, Vector((0,1,0))) @
                                                 Matrix.Scale(0.08, 4, Vector((0,0,1))))
                                                 
        if i % 2 == 0:
            for pt_b, pt_t in [(cl, rl), (cr, rr)]:
                v_line = pt_t - pt_b
                bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=4,
                                      radius1=0.025, radius2=0.025, depth=v_line.length,
                                      matrix=Matrix.Translation((pt_b + pt_t)/2.0) @
                                             v_line.to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                             
    for pts in [cables_left, cables_right, rail_left, rail_right]:
        for k in range(len(pts) - 1):
            seg = pts[k+1] - pts[k]
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=5,
                                  radius1=0.04, radius2=0.04, depth=seg.length,
                                  matrix=Matrix.Translation((pts[k] + pts[k+1])/2.0) @
                                         seg.to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                         
    for anchor_pt, sign in [(start_pt, 1), (end_pt, -1)]:
        for side in [-1, 1]:
            post_base = anchor_pt + perp_h * (width * 0.55 * side)
            post_top = post_base + Vector((0, 0, 2.2))
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                                  radius1=0.14, radius2=0.12, depth=2.2,
                                  matrix=Matrix.Translation((post_base + post_top)/2.0))
        t_left = anchor_pt - perp_h * (width * 0.55) + Vector((0, 0, 2.1))
        t_right = anchor_pt + perp_h * (width * 0.55) + Vector((0, 0, 2.1))
        t_diff = t_right - t_left
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                              radius1=0.10, radius2=0.10, depth=t_diff.length,
                              matrix=Matrix.Translation((t_left + t_right)/2.0) @
                                     t_diff.to_track_quat('Z', 'Y').to_matrix().to_4x4())
                                     
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["BoisPlanches"])
    me.materials.append(mats["Corde"])
    for poly in me.polygons:
        poly.use_smooth = False
        
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# GÉOMÉTRIE : BELVÉDÈRE D'OBSERVATION (ARBRE GAMMA)
# ==============================================================================
def create_lookout_gazebo(name, pos, radius, col, mats):
    bm = bmesh.new()
    sides = 8
    pillar_h = 3.2
    roof_h = 2.4
    
    for i in range(sides):
        angle = i * (2.0 * math.pi / sides)
        p_base = Vector((pos[0] + math.cos(angle) * radius, pos[1] + math.sin(angle) * radius, pos[2]))
        p_top = Vector((pos[0] + math.cos(angle) * radius, pos[1] + math.sin(angle) * radius, pos[2] + pillar_h))
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                              radius1=0.12, radius2=0.10, depth=pillar_h,
                              matrix=Matrix.Translation((p_base + p_top)/2.0))
                              
    apex = Vector((pos[0], pos[1], pos[2] + pillar_h + roof_h))
    v_apex = bm.verts.new(apex)
    roof_rim_verts = []
    eave_r = radius * 1.25
    for i in range(sides):
        angle = i * (2.0 * math.pi / sides)
        roof_rim_verts.append(bm.verts.new((pos[0] + math.cos(angle) * eave_r,
                                            pos[1] + math.sin(angle) * eave_r,
                                            pos[2] + pillar_h - 0.2)))
        
    bm.verts.ensure_lookup_table()
    for i in range(sides):
        i_next = (i + 1) % sides
        bm.faces.new((roof_rim_verts[i], roof_rim_verts[i_next], v_apex))
        
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                          radius1=0.20, radius2=0.02, depth=0.8,
                          matrix=Matrix.Translation(apex + Vector((0, 0, 0.4))))
                          
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    
    me.materials.append(mats["Toiture"])
    me.materials.append(mats["BoisPoutres"])
    for poly in me.polygons:
        poly.use_smooth = False
        
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

# ==============================================================================
# ACCESSOIRES ET MOBILIER DU VILLAGE
# ==============================================================================
def create_lantern(name, pos, col, mats, light_col):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.28, matrix=Matrix.Translation(pos))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=4,
                          radius1=0.20, radius2=0.02, depth=0.18,
                          matrix=Matrix.Translation(pos + Vector((0, 0, 0.22))))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["LanterneLueur"])
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    
    light_data = bpy.data.lights.new(name=f"{name}_Light", type='POINT')
    light_data.energy = 45.0
    light_data.color = (1.0, 0.72, 0.32)
    light_data.shadow_soft_size = 0.35
    light_data.cutoff_distance = 16.0
    
    light_obj = bpy.data.objects.new(name=f"{name}_PointLight", object_data=light_data)
    light_obj.location = pos
    light_col.objects.link(light_obj)
    return obj, light_obj

def create_bench(name, pos, rot_z, col, mats):
    bm = bmesh.new()
    t = Matrix.Translation(pos) @ Matrix.Rotation(rot_z, 4, 'Z')
    bmesh.ops.create_cube(bm, size=1.0, matrix=t @ Matrix.Translation(Vector((0, 0, 0.45))) @ Matrix.Scale(1.4, 4, Vector((1,0,0))) @ Matrix.Scale(0.45, 4, Vector((0,1,0))) @ Matrix.Scale(0.06, 4, Vector((0,0,1))))
    bmesh.ops.create_cube(bm, size=1.0, matrix=t @ Matrix.Translation(Vector((0, 0.20, 0.82))) @ Matrix.Scale(1.4, 4, Vector((1,0,0))) @ Matrix.Scale(0.06, 4, Vector((0,1,0))) @ Matrix.Scale(0.35, 4, Vector((0,0,1))))
    for lx in [-0.6, 0.6]:
        for ly in [-0.16, 0.16]:
            bmesh.ops.create_cube(bm, size=1.0, matrix=t @ Matrix.Translation(Vector((lx, ly, 0.22))) @ Matrix.Scale(0.08, 4, Vector((1,0,0))) @ Matrix.Scale(0.08, 4, Vector((0,1,0))) @ Matrix.Scale(0.44, 4, Vector((0,0,1))))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisPlanches"])
    for p in me.polygons: p.use_smooth = False
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

def create_firewood_stack(name, pos, rot_z, col, mats):
    bm = bmesh.new()
    t = Matrix.Translation(pos) @ Matrix.Rotation(rot_z, 4, 'Z')
    for layer in range(3):
        for log_i in range(4 - layer):
            lx = (log_i - (3 - layer)/2.0) * 0.22
            lz = layer * 0.18 + 0.10
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                                  radius1=0.09, radius2=0.09, depth=0.85,
                                  matrix=t @ Matrix.Translation(Vector((lx, 0, lz))) @ Matrix.Rotation(math.pi/2, 4, 'X'))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisPoutres"])
    for p in me.polygons: p.use_smooth = False
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

def create_telescope(name, pos, rot_z, tilt_deg, col, mats):
    bm = bmesh.new()
    t = Matrix.Translation(pos) @ Matrix.Rotation(rot_z, 4, 'Z')
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0)
        leg_base = Vector((math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0))
        leg_top = Vector((0, 0, 1.15))
        diff = leg_top - leg_base
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=5,
                              radius1=0.035, radius2=0.025, depth=diff.length,
                              matrix=t @ Matrix.Translation((leg_base + leg_top)/2.0) @ diff.to_track_quat('Z', 'Y').to_matrix().to_4x4())
    tube_tilt = Matrix.Rotation(math.radians(tilt_deg), 4, 'X')
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                          radius1=0.09, radius2=0.06, depth=1.1,
                          matrix=t @ Matrix.Translation(Vector((0, 0, 1.20))) @ tube_tilt @ Matrix.Rotation(math.pi/2, 4, 'Y'))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisPoutres"])
    for p in me.polygons: p.use_smooth = False
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

def create_brazier(name, pos, col, mats, col_lights):
    bm = bmesh.new()
    t = Matrix.Translation(pos)
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0)
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=5,
                              radius1=0.04, radius2=0.04, depth=0.9,
                              matrix=t @ Matrix.Translation(Vector((math.cos(ang)*0.35, math.sin(ang)*0.35, 0.45))))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                          radius1=0.55, radius2=0.35, depth=0.30,
                          matrix=t @ Matrix.Translation(Vector((0, 0, 0.95))))
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.40,
                               matrix=t @ Matrix.Translation(Vector((0, 0, 1.05))))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisSombre"])
    me.materials.append(mats["LanterneLueur"])
    for idx, p in enumerate(me.polygons):
        p.use_smooth = False
        p.material_index = 1 if p.center.z > pos.z + 0.98 else 0
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    
    l_data = bpy.data.lights.new(f"{name}_Light", 'POINT')
    l_data.color = (1.0, 0.65, 0.22)
    l_data.energy = 55.0
    l_data.shadow_soft_size = 0.4
    l_obj = bpy.data.objects.new(f"{name}_LightObj", l_data)
    l_obj.location = pos + Vector((0, 0, 1.2))
    col_lights.objects.link(l_obj)
    return obj, l_obj

def create_barrel(name, pos, col, mats):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                          radius1=0.42, radius2=0.36, depth=0.95,
                          matrix=Matrix.Translation(pos + Vector((0, 0, 0.47))))
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisPoutres"])
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

def create_crate(name, pos, size, rot_z, col, mats):
    bm = bmesh.new()
    rot_m = Matrix.Rotation(rot_z, 4, 'Z')
    bmesh.ops.create_cube(bm, size=size, matrix=Matrix.Translation(pos + Vector((0,0,size/2))) @ rot_m)
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mats["BoisPlanches"])
    obj = bpy.data.objects.new(name, me)
    col.objects.link(obj)
    return obj

def create_ground_dressing(col, mats):
    rock_locs = [
        (-14, -8, 0.5), (10, 8, 0.6), (-6, 18, 0.8), (28, -6, 1.2),
        (-22, 14, 0.4), (6, -18, 1.0), (32, 22, 1.4), (-18, -26, 0.8)
    ]
    for idx, rloc in enumerate(rock_locs):
        bm = bmesh.new()
        rx, ry, rz = rloc
        r_scale = R.uniform(1.4, 3.2)
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r_scale)
        for v in bm.verts:
            v.co.x *= R.uniform(0.8, 1.25)
            v.co.y *= R.uniform(0.8, 1.25)
            v.co.z *= R.uniform(0.5, 0.9)
        me = bpy.data.meshes.new(f"Rocher_Foret_{idx+1:02d}_Mesh")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(mats["Roche"])
        for p in me.polygons:
            p.use_smooth = False
        obj = bpy.data.objects.new(f"Rocher_Foret_{idx+1:02d}", me)
        obj.location = Vector((rx, ry, rz))
        col.objects.link(obj)

# ==============================================================================
# ÉCLAIRAGE ET CAMÉRAS
# ==============================================================================
def look_at(cam_obj, target_pos):
    direction = target_pos - cam_obj.location
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam_obj.rotation_euler = rot_quat.to_euler()

def setup_lighting_and_cameras(col_light, col_cam):
    # Soleil principal
    sun_data = bpy.data.lights.new(name="Soleil_Canopee", type='SUN')
    sun_data.energy = 6.0
    sun_data.color = (1.0, 0.96, 0.90)
    sun_data.angle = math.radians(2.0)
    sun_obj = bpy.data.objects.new("Soleil_Canopee", sun_data)
    sun_dir = Vector((1.2, 1.0, -1.1)).normalized()
    sun_obj.rotation_euler = sun_dir.to_track_quat('-Z', 'Y').to_euler()
    col_light.objects.link(sun_obj)
    
    # Soleil doré d'accentuation (rim light)
    rim_data = bpy.data.lights.new("Soleil_Dore_Accent", 'SUN')
    rim_data.energy = 2.8
    rim_data.color = (1.0, 0.88, 0.68)
    rim_obj = bpy.data.objects.new("Soleil_Dore_Accent", rim_data)
    dir_rim = Vector((-1.0, -0.8, -0.7)).normalized()
    rim_obj.rotation_euler = dir_rim.to_track_quat('-Z', 'Y').to_euler()
    col_light.objects.link(rim_obj)
    
    # Lumière douce du ciel
    fill_data = bpy.data.lights.new("Ciel_Ambiance_Fill", 'SUN')
    fill_data.energy = 1.2
    fill_data.color = (0.35, 0.55, 0.70)
    fill_obj = bpy.data.objects.new("Ciel_Ambiance_Fill", fill_data)
    fill_obj.rotation_euler = Euler((math.radians(15), 0, math.radians(-70)), 'XYZ')
    col_light.objects.link(fill_obj)
    
    # Ambiance World
    world = bpy.context.scene.world or bpy.data.worlds.new("World_Foret")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.06, 0.12, 0.16, 1.0)
        bg.inputs["Strength"].default_value = 0.85
        
    # Les 6 caméras cinématiques
    cams_def = [
        ("Camera_01_Vue_Ensemble", Vector((-52.0, -58.0, 32.0)), Vector((6.0, 4.0, 26.0)), 22.0),
        ("Camera_02_Ascension_Champignons", Vector((-14.0, -10.0, 5.0)), Vector((-3.5, -1.0, 6.0)), 28.0),
        ("Camera_03_Village_Canopee", Vector((18.5, 10.5, 41.2)), Vector((0.0, 0.0, 39.5)), 28.0),
        ("Camera_04_Pont_Suspendu", Vector((7.5, 4.2, 39.5)), Vector((17.2, 9.6, 40.5)), 26.0),
        ("Camera_05_Depart_Sol", Vector((-9.5, 7.2, 1.4)), Vector((-2.0, 2.0, 16.0)), 20.0),
        ("Camera_06_Belvedere_Panorama", Vector((9.0, -28.0, 46.5)), Vector((14.0, -22.0, 45.0)), 24.0),
    ]
    
    cam_objs = []
    for cname, pos, target, lens in cams_def:
        cam_data = bpy.data.cameras.new(name=cname)
        cam_data.lens = lens
        cam_data.clip_end = 500.0
        cam_obj = bpy.data.objects.new(name=cname, object_data=cam_data)
        cam_obj.location = pos
        look_at(cam_obj, target)
        col_cam.objects.link(cam_obj)
        cam_objs.append(cam_obj)
        
    bpy.context.scene.camera = cam_objs[0]
    return cam_objs

# ==============================================================================
# VALIDATION MATHÉMATIQUE DU GAMEPLAY ET SAUTS
# ==============================================================================
def validate_ascent_gameplay(shrooms, plat_deck_z=38.12):
    report = {
        "jumps": [],
        "all_valid": True,
        "max_dz": 0.0,
        "min_dz": 999.0,
        "max_dxy": 0.0,
        "total_steps": len(shrooms)
    }
    
    for i in range(len(shrooms) - 1):
        s1, p1 = shrooms[i]
        s2, p2 = shrooms[i+1]
        
        dz = p2.z - p1.z
        d_xy = math.hypot(p2.x - p1.x, p2.y - p1.y)
        d_3d = (p2 - p1).length
        
        is_valid = (dz <= 1.05) and (d_xy <= 3.5)
        if not is_valid:
            report["all_valid"] = False
            
        report["jumps"].append({
            "step": i + 1,
            "from": s1.name,
            "to": s2.name,
            "dz": round(dz, 2),
            "d_xy": round(d_xy, 2),
            "d_3d": round(d_3d, 2),
            "is_valid": is_valid
        })
        report["max_dz"] = max(report["max_dz"], dz)
        report["min_dz"] = min(report["min_dz"], dz)
        report["max_dxy"] = max(report["max_dxy"], d_xy)
        
    last_z = shrooms[-1][1].z
    dz_platform = plat_deck_z - last_z
    report["step_to_platform"] = {
        "dz": round(dz_platform, 2),
        "is_valid": dz_platform <= 1.05
    }
    if dz_platform > 1.05:
        report["all_valid"] = False
        
    return report

# ==============================================================================
# FONCTION PRINCIPALE
# ==============================================================================
def generate_environment():
    print("=== Démarrage de la génération de la Forêt des Arbres Géants & Village Perché ===")
    clean_scene()
    
    top_col = get_or_create_collection(COLLECTION_MAIN)
    col_env = get_or_create_collection("00 • Sol et Relief", top_col)
    col_trees = get_or_create_collection("01 • Arbres Géants — Troncs et Branches", top_col)
    col_canopy = get_or_create_collection("02 • Arbres Géants — Canopée et Feuillage", top_col)
    col_shrooms = get_or_create_collection("03 • Escalier Fongique d'Ascension", top_col)
    col_village_plat = get_or_create_collection("04 • Village Perché — Plateformes", top_col)
    col_village_houses = get_or_create_collection("05 • Village Perché — Cabanes", top_col)
    col_village_bridges = get_or_create_collection("06 • Village Perché — Ponts Suspendus", top_col)
    col_props = get_or_create_collection("07 • Village Perché — Accessoires et Barils", top_col)
    col_lights = get_or_create_collection("08 • Éclairage et Lanternes", top_col)
    col_cams = get_or_create_collection("09 • Caméras de Présentation", top_col)
    
    mats = setup_all_materials()
    create_forest_terrain(col_env, mats, size=120.0, res=36)
    create_ground_dressing(col_env, mats)
    
    # 1. Arbres Géants principaux
    tree_alpha, tips_alpha = create_giant_tree(
        "Arbre_Geant_Alpha", Vector((0, 0, 0)), 56.0, 5.2, 3.0, 6, 14.0, 6, 16.0, col_trees, mats)
    create_canopy_foliage("Feuillage_Arbre_Alpha", tips_alpha, col_canopy, mats)
    create_hanging_lianas("Lianes_Arbre_Alpha", tips_alpha, col_canopy, mats)
    
    tree_beta, tips_beta = create_giant_tree(
        "Arbre_Geant_Beta", Vector((22.0, 12.0, 0.5)), 52.0, 4.4, 2.6, 5, 12.0, 5, 14.0, col_trees, mats)
    create_canopy_foliage("Feuillage_Arbre_Beta", tips_beta, col_canopy, mats)
    create_hanging_lianas("Lianes_Arbre_Beta", tips_beta, col_canopy, mats)
    
    tree_gamma, tips_gamma = create_giant_tree(
        "Arbre_Geant_Gamma", Vector((14.0, -22.0, 1.0)), 60.0, 4.2, 2.4, 5, 11.0, 5, 13.0, col_trees, mats)
    create_canopy_foliage("Feuillage_Arbre_Gamma", tips_gamma, col_canopy, mats)
    create_hanging_lianas("Lianes_Arbre_Gamma", tips_gamma, col_canopy, mats)
    
    # 2. Arbres Sentinelles
    sentinels = [
        ("Arbre_Sentinelle_Ouest", Vector((-30.0, -14.0, 0.8)), 42.0, 3.2, 1.8),
        ("Arbre_Sentinelle_Nord", Vector((-10.0, 32.0, 1.2)), 45.0, 3.4, 2.0),
        ("Arbre_Sentinelle_Est", Vector((38.0, -6.0, 1.4)), 40.0, 3.0, 1.8),
        ("Arbre_Sentinelle_Sud", Vector((-14.0, -32.0, 0.6)), 44.0, 3.2, 1.9),
    ]
    for s_name, s_pos, s_h, s_br, s_tr in sentinels:
        s_tree, s_tips = create_giant_tree(s_name, s_pos, s_h, s_br, s_tr, 4, 8.0, 4, 10.0, col_trees, mats)
        create_canopy_foliage(f"Feuillage_{s_name}", s_tips, col_canopy, mats)
        
    # 3. Escalier Fongique (37 marches calibrées)
    shrooms = create_fungal_ascent_path(col_shrooms, mats, col_lights)
    
    # 4. Village Perché
    create_village_platform("Plateforme_01_Arbre_Alpha", Vector((0, 0, 38.0)), 8.6, 2.8, col_village_plat, mats)
    create_village_platform("Plateforme_02_Arbre_Beta", Vector((22.0, 12.0, 40.0)), 6.8, 2.4, col_village_plat, mats)
    create_village_platform("Plateforme_03_Arbre_Gamma", Vector((14.0, -22.0, 44.0)), 5.8, 2.2, col_village_plat, mats)
    
    create_treehouse_cabin("Cabane_Grande_Maison_Ancien", Vector((-2.2, 1.8, 38.12)), (5.6, 4.4, 4.2), math.radians(-35), col_village_houses, mats, "lodge")
    create_treehouse_cabin("Cabane_Herboriste", Vector((23.2, 13.8, 40.12)), (4.0, 3.4, 3.6), math.radians(45), col_village_houses, mats, "herbalist")
    create_lookout_gazebo("Pavillon_Belvedere_Vigie", Vector((14.0, -22.0, 44.12)), 3.8, col_village_houses, mats)
    
    p_start_b1 = Vector((6.8, 3.8, 38.12))
    p_end_b1 = Vector((17.2, 9.6, 40.12))
    create_suspension_bridge("Pont_Suspendu_des_Brumes", p_start_b1, p_end_b1, 1.6, 1.2, col_village_bridges, mats)
    
    p_start_b2 = Vector((20.8, 7.2, 40.12))
    p_end_b2 = Vector((15.2, -17.2, 44.12))
    create_suspension_bridge("Pont_Suspendu_Celeste", p_start_b2, p_end_b2, 1.5, 1.5, col_village_bridges, mats)
    
    # 5. Accessoires, mobilier et vie du village
    create_lantern("Lanterne_Porche_Lodge", Vector((-1.0, 0.2, 41.2)), col_props, mats, col_lights)
    create_lantern("Lanterne_Entree_Escalier", Vector((5.8, 1.2, 39.5)), col_props, mats, col_lights)
    create_lantern("Lanterne_Depart_Pont1", Vector((6.8, 3.8, 40.2)), col_props, mats, col_lights)
    create_lantern("Lanterne_Arrivee_Pont1", Vector((17.2, 9.6, 42.2)), col_props, mats, col_lights)
    create_lantern("Lanterne_Depart_Pont2", Vector((20.8, 7.2, 42.2)), col_props, mats, col_lights)
    create_lantern("Lanterne_Milieu_Pont1", (p_start_b1 + p_end_b1)/2.0 + Vector((0, 0, 2.0)), col_props, mats, col_lights)
    create_lantern("Lanterne_Belvedere", Vector((14.0, -22.0, 47.0)), col_props, mats, col_lights)
    create_lantern("Lanterne_Palier_Champignons", Vector((18.0, 10.5, 25.5)), col_props, mats, col_lights)
    
    create_barrel("Baril_01", Vector((2.5, -4.5, 38.12)), col_props, mats)
    create_barrel("Baril_02", Vector((3.2, -4.2, 38.12)), col_props, mats)
    create_crate("Caisse_01", Vector((-4.5, -2.5, 38.12)), 0.8, math.radians(20), col_props, mats)
    create_crate("Caisse_02", Vector((-4.8, -1.8, 38.12)), 0.65, math.radians(-15), col_props, mats)
    create_barrel("Baril_03", Vector((23.5, 8.5, 40.12)), col_props, mats)
    
    # Nouveaux accessoires de vie
    create_bench("Banc_Porche_Lodge", Vector((-3.6, 0.2, 38.12)), math.radians(-35), col_props, mats)
    create_firewood_stack("Tas_De_Buches", Vector((-5.2, 0.8, 38.12)), math.radians(55), col_props, mats)
    create_telescope("Telescope_Belvedere", Vector((13.2, -24.8, 44.12)), math.radians(120), 15, col_props, mats)
    create_brazier("Brasero_Signal_Belvedere", Vector((14.0, -22.0, 44.12)), col_props, mats, col_lights)
    
    # 6. Éclairage et Caméras
    cam_objs = setup_lighting_and_cameras(col_lights, col_cams)
    
    # 7. Validation Gameplay
    validation = validate_ascent_gameplay(shrooms, plat_deck_z=38.12)
    val_path = os.path.join(os.path.dirname(bpy.data.filepath), "ascent_path_validation.json")
    with open(val_path, "w", encoding="utf-8") as f:
        json.dump(validation, f, indent=2)
    print(f"-> Rapport de validation du parcours enregistré dans : {val_path}")
    print(f"-> Validation 100% franchissable : {validation['all_valid']} (Max dz: {validation['max_dz']}m, Max dxy: {validation['max_dxy']}m)")
    
    bpy.ops.wm.save_mainfile()
    
    return {
        "status": "success",
        "objects_count": len(bpy.data.objects),
        "materials_count": len(bpy.data.materials),
        "shrooms_count": len(shrooms),
        "validation": validation,
        "cameras": [c.name for c in cam_objs]
    }

if __name__ == "__main__":
    generate_environment()
