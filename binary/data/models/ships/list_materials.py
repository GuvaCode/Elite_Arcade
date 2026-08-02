import struct
import json
import sys

def parse_glb(path):
    with open(path, 'rb') as f:
        magic, version, length = struct.unpack('<III', f.read(12))
        chunk_len, chunk_type = struct.unpack('<II', f.read(8))
        return json.loads(f.read(chunk_len))

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else 'adder.glb'
    gltf = parse_glb(path)

    materials = gltf.get('materials', [])
    textures = gltf.get('textures', [])
    images = gltf.get('images', [])

    print(f"Materials: {len(materials)}\n")
    for i, mat in enumerate(materials):
        name = mat.get('name', f'(unnamed_{i})')
        pbr = mat.get('pbrMetallicRoughness', {})
        print(f"[{i}] {name}")

        if 'baseColorFactor' in pbr:
            print(f"  baseColorFactor: {pbr['baseColorFactor']}")
        if 'baseColorTexture' in pbr:
            ti = pbr['baseColorTexture'].get('index', '?')
            img_uri = images[textures[ti]['source']].get('uri', '(embedded)') if ti < len(textures) else '?'
            print(f"  baseColorTexture: {ti} -> {img_uri}")
        if 'metallicFactor' in pbr:
            print(f"  metallicFactor: {pbr['metallicFactor']}")
        if 'roughnessFactor' in pbr:
            print(f"  roughnessFactor: {pbr['roughnessFactor']}")
        if 'metallicRoughnessTexture' in pbr:
            print(f"  metallicRoughnessTexture: {pbr['metallicRoughnessTexture'].get('index', '?')}")
        if 'normalTexture' in mat:
            print(f"  normalTexture: {mat['normalTexture'].get('index', '?')}")
        if 'emissiveFactor' in mat:
            print(f"  emissiveFactor: {mat['emissiveFactor']}")
        if 'alphaMode' in mat:
            print(f"  alphaMode: {mat['alphaMode']}")
        if 'doubleSided' in mat:
            print(f"  doubleSided: {mat['doubleSided']}")
        print()

if __name__ == '__main__':
    main()
