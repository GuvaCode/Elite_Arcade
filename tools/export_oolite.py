#!BPY

"""
Name 'Import Oolite DAT'
Blender: 400
Group: 'Import'
Tooltip 'Import Oolite mesh'
"""

bl_info = {
    "name": "Import Oolite (.dat)",
    "author": "Vadim Gunko. basedn on code by Ben Merritt",
    "blender": (4, 0, 0),
    "version": (0, 1, 0),
    "location": "File > Import",
    "description": "Imports an Oolite .dat mesh file",
    "category": "Import-Export",
}

import os
import bpy
import mathutils
from mathutils import Vector


def convert_coords_import(vec):
    """Convert coordinates from Oolite to Blender coordinate system"""
    return Vector((vec[0], -vec[2], vec[1]))


def parse_float(text):
    """Safely parse float from string"""
    try:
        return float(text.strip())
    except:
        return 0.0


def parse_vector(text):
    """Parse a vector from string (space or comma separated)"""
    text = text.replace(',', ' ')
    parts = text.strip().split()
    
    if len(parts) >= 3:
        try:
            x = parse_float(parts[0])
            y = parse_float(parts[1])
            z = parse_float(parts[2])
            return [x, y, z]
        except:
            pass
    return None


def parse_face_vertices(line):
    """Extract vertex indices from a face line"""
    line = line.strip()
    line = line.replace(',', ' ')
    parts = line.split()
    
    for i, part in enumerate(parts):
        if part == '3' and i + 3 < len(parts):
            try:
                v1 = int(parts[i + 1])
                v2 = int(parts[i + 2])
                v3 = int(parts[i + 3])
                return [v1, v2, v3]
            except:
                pass
    return []


def parse_uv_data(line):
    """Extract UV coordinates from a texture line"""
    line = line.strip()
    line = line.replace(',', ' ')
    parts = line.split()
    
    if len(parts) >= 6:
        uvs = []
        for i in range(3, len(parts) - 1, 2):
            if i + 1 < len(parts):
                try:
                    u = parse_float(parts[i])
                    v = parse_float(parts[i + 1])
                    uvs.append([u, 1.0 - v])
                except:
                    pass
        if len(uvs) >= 3:
            return uvs[:3]
    return []


def read_oolite_dat(filename, use_file_normals=False):
    """Main import function"""
    print("=" * 60)
    print(f"Importing: {os.path.basename(filename)}")
    print("=" * 60)
    
    with open(filename, 'r') as f:
        lines = [line.rstrip() for line in f]
    
    vertices = []
    faces = []
    normals = []
    uvs_per_face = []
    material_names = []
    
    # First pass - read NAMES section
    current_section = None
    for line in lines:
        line = line.strip()
        if not line or line.startswith('//'):
            continue
        
        if line.upper() == 'NAMES':
            current_section = 'NAMES'
            continue
        elif line.upper() == 'END':
            break
        elif line.upper() in ['VERTEX', 'FACES', 'NORMALS', 'TEXTURES']:
            current_section = None
            continue
        
        if current_section == 'NAMES':
            material_names.append(line)
    
    print(f"Materials: {material_names}")
    
    # Second pass - read geometry
    current_section = None
    
    for line in lines:
        line = line.strip()
        if not line or line.startswith('//'):
            continue
        
        upper = line.upper()
        
        if upper == 'VERTEX':
            current_section = 'VERTEX'
            continue
        elif upper == 'FACES':
            current_section = 'FACES'
            continue
        elif upper == 'NORMALS':
            current_section = 'NORMALS'
            continue
        elif upper == 'TEXTURES':
            current_section = 'TEXTURES'
            continue
        elif upper in ['NAMES', 'END']:
            current_section = None
            continue
        elif line.startswith('NVERTS') or line.startswith('NFACES'):
            continue
        
        if current_section == 'VERTEX':
            vec = parse_vector(line)
            if vec:
                vertices.append(vec)
        
        elif current_section == 'FACES':
            face_verts = parse_face_vertices(line)
            if len(face_verts) == 3:
                faces.append(face_verts)
        
        elif current_section == 'NORMALS' and use_file_normals:
            vec = parse_vector(line)
            if vec:
                normals.append(vec)
        
        elif current_section == 'TEXTURES':
            uvs = parse_uv_data(line)
            if len(uvs) == 3:
                uvs_per_face.append(uvs)
    
    print(f"\nData summary:")
    print(f"  Vertices: {len(vertices)}")
    print(f"  Faces: {len(faces)}")
    print(f"  Normals in file: {len(normals)} (using: {use_file_normals})")
    print(f"  UV maps: {len(uvs_per_face)}")
    
    if len(vertices) == 0:
        raise Exception("No vertices found")
    if len(faces) == 0:
        raise Exception("No faces found")
    
    # Create mesh
    mesh_name = os.path.basename(filename).replace('.dat', '').replace('.txt', '')
    mesh = bpy.data.meshes.new(mesh_name)
    obj = bpy.data.objects.new(mesh_name, mesh)
    
    bpy.context.collection.objects.link(obj)
    
    # Convert vertices
    blender_verts = [convert_coords_import(v) for v in vertices]
    
    # Create mesh
    mesh.from_pydata(blender_verts, [], faces)
    mesh.update()
    
    # Create materials
    if material_names:
        for mat_name in material_names:
            mat = bpy.data.materials.new(name=mat_name)
            mat.use_nodes = True
            obj.data.materials.append(mat)
            
            # Try to find texture
            img_path = None
            dat_dir = os.path.dirname(filename)
            
            for ext in ['.png', '.jpg', '.jpeg', '.tga', '.bmp']:
                test_path = os.path.join(dat_dir, mat_name + ext)
                if os.path.exists(test_path):
                    img_path = test_path
                    break
            
            if img_path:
                try:
                    img = bpy.data.images.load(img_path)
                    
                    nodes = mat.node_tree.nodes
                    nodes.clear()
                    
                    tex_node = nodes.new(type='ShaderNodeTexImage')
                    tex_node.location = (-300, 0)
                    tex_node.image = img
                    
                    bsdf = nodes.new(type='ShaderNodeBsdfPrincipled')
                    bsdf.location = (0, 0)
                    
                    output = nodes.new(type='ShaderNodeOutputMaterial')
                    output.location = (300, 0)
                    
                    links = mat.node_tree.links
                    links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
                    links.new(bsdf.outputs['BSDF'], output.inputs['Surface'])
                    
                    print(f"  Loaded texture: {img_path}")
                except:
                    mat.use_nodes = False
                    mat.diffuse_color = (0.8, 0.8, 0.8, 1.0)
            else:
                mat.use_nodes = False
                mat.diffuse_color = (0.8, 0.8, 0.8, 1.0)
    else:
        mat = bpy.data.materials.new(name="Material")
        mat.use_nodes = False
        mat.diffuse_color = (0.8, 0.8, 0.8, 1.0)
        obj.data.materials.append(mat)
    
    # Add UVs
    if uvs_per_face:
        print("Adding UVs...")
        uv_layer = mesh.uv_layers.new(name="UVMap")
        
        for i, face_uvs in enumerate(uvs_per_face):
            if i < len(mesh.polygons):
                poly = mesh.polygons[i]
                poly.material_index = 0
                
                for j, loop_idx in enumerate(poly.loop_indices):
                    if j < len(face_uvs):
                        uv_layer.data[loop_idx].uv = face_uvs[j]
    
    # IMPORTANT: Only use normals from file if explicitly requested
    # Otherwise let Blender calculate smooth normals
    if use_file_normals and normals and len(normals) >= len(faces):
        print("Using normals from file...")
        mesh.create_normals_split()
        loop_normals = []
        
        for i, face in enumerate(mesh.polygons):
            if i < len(normals):
                normal = convert_coords_import(normals[i])
                # Normalize just in case
                normal = Vector(normal).normalized()
                for _ in face.loop_indices:
                    loop_normals.append(normal)
            else:
                for _ in face.loop_indices:
                    loop_normals.append(face.normal)
        
        mesh.normals_split_custom_set(loop_normals)
        mesh.use_auto_smooth = True
    else:
        print("Using Blender's calculated normals (smooth shading)")
        # Set smooth shading for all faces
        for face in mesh.polygons:
            face.use_smooth = True
    
    # Select object
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    
    print(f"\nSuccessfully imported: {filename}")
    return obj


class Importer(bpy.types.Operator):
    """Importer for Oolite .dat meshes"""
    bl_idname = "import_scene.oolite_dat"
    bl_label = "Import Oolite .dat"
    bl_options = {'PRESET', 'UNDO'}

    filename_ext = ".dat"
    
    filepath: bpy.props.StringProperty(subtype="FILE_PATH")
    
    filter_glob: bpy.props.StringProperty(
        default="*.dat;*.txt",
        options={'HIDDEN'}
    )
    
    use_file_normals: bpy.props.BoolProperty(
        name="Use normals from file",
        description="Use normals stored in the .dat file (may cause artifacts). If disabled, Blender calculates smooth normals",
        default=False
    )

    @classmethod
    def poll(cls, context):
        return True

    def execute(self, context):
        try:
            read_oolite_dat(self.filepath, self.use_file_normals)
            self.report({'INFO'}, f"Successfully imported from {self.filepath}")
            return {'FINISHED'}
        except Exception as e:
            self.report({'ERROR'}, str(e))
            print(f"\nImport error: {e}")
            import traceback
            traceback.print_exc()
            return {'CANCELLED'}

    def invoke(self, context, event):
        context.window_manager.fileselect_add(self)
        return {'RUNNING_MODAL'}


def menu_func(self, context):
    self.layout.operator_context = 'INVOKE_DEFAULT'
    self.layout.operator(Importer.bl_idname, text="Oolite (.dat)")


def register():
    bpy.utils.register_class(Importer)
    bpy.types.TOPBAR_MT_file_import.append(menu_func)


def unregister():
    bpy.utils.unregister_class(Importer)
    bpy.types.TOPBAR_MT_file_import.remove(menu_func)


if __name__ == "__main__":
    register()
