"""Pack Sculta's Sentinel scene into three rigid vertex-colored meshes and a bark clip."""
import json
import math
from pathlib import Path
import struct
import sys

source = Path(sys.argv[1]).read_bytes()
end = 20 + struct.unpack_from('<I', source, 12)[0]
scene = json.loads(source[20:end])
raw = source[end+8:]
data = bytearray()
views, accessors, meshes = [], [], []


def read(index, fmt):
    acc = scene['accessors'][index]
    view = scene['bufferViews'][acc['bufferView']]
    assert 'byteStride' not in view and not acc.get('byteOffset')
    start = view.get('byteOffset', 0)
    return struct.iter_unpack('<'+fmt, raw[start:start+view['byteLength']])


def store(rows, kind, target=None, indices=False):
    while len(data) % 4:
        data.append(0)
    start = len(data)
    for row in rows:
        data.extend(struct.pack('<H' if indices else '<%df' % len(row), *row))
    view = dict(buffer=0, byteOffset=start, byteLength=len(data)-start)
    if target:
        view['target'] = target
    views.append(view)
    acc = dict(bufferView=len(views)-1, componentType=5123 if indices else 5126,
               count=len(rows), type=kind)
    if kind in ('SCALAR', 'VEC3'):
        acc.update(min=list(map(min, zip(*rows))), max=list(map(max, zip(*rows))))
    accessors.append(acc)
    return len(accessors)-1


hinge = [0, 1.8, -1.305]
groups = [[], [], []]
for node in scene['nodes']:
    name = node['name']
    if name in ('Jaw', 'SilverChin', 'Tongue'):
        groups[2].append(node)
    elif name.startswith(('Fore', 'Hind', 'ID')) or name in ('Tail','barrel','ruff','TagRing','Collar'):
        groups[0].append(node)
    else:
        groups[1].append(node)

for group, parts in enumerate(groups):
    pos, normals, colors, faces = [], [], [], []
    origin = hinge if group == 2 else [0]*3
    for part in parts:
        assert 'rotation' not in part and 'matrix' not in part
        scale = part.get('scale', [1]*3)
        offset = part.get('translation', [0]*3)
        for prim in scene['meshes'][part['mesh']]['primitives']:
            mat = scene['materials'][prim['material']]['pbrMetallicRoughness']
            attrs = prim['attributes']
            base = len(pos)
            idx = prim['indices']
            assert scene['accessors'][idx]['componentType'] == 5123
            faces.extend((base+i,) for i, in read(idx, 'H'))
            for point in read(attrs['POSITION'], '3f'):
                pos.append([x*s+t-o for x,s,t,o in zip(point,scale,offset,origin)])
                colors.append(mat['baseColorFactor'])
            for normal in read(attrs['NORMAL'], '3f'):
                n = [x/s for x,s in zip(normal,scale)]
                length = math.hypot(*n)
                normals.append([x/length for x in n])
    attributes = dict(POSITION=store(pos,'VEC3',34962), NORMAL=store(normals,'VEC3',34962),
                      COLOR_0=store(colors,'VEC4',34962))
    meshes.append(dict(primitives=[dict(attributes=attributes, material=0,
                                       indices=store(faces,'SCALAR',34963,True))]))

nodes = [
    dict(name='Mappo_Sentinel',mesh=0),
    dict(name='HeadRoot',children=[2,3,4,5]),
    dict(name='Mappo_HeadMesh',mesh=1),
    dict(name='Mappo_JawPivot',translation=hinge,children=[6]),
    dict(name='MouthAnchor',translation=[0,1.795,-1.815]),
    dict(name='GlassesAnchor',translation=[0,2.20,-1.42]),
    dict(name='Mappo_LowerJaw',mesh=2),
    dict(name='CollarAnchor',translation=[0,1.65,-.66]),
    dict(name='PinAnchor',translation=[0,1.761,-.084]),
]
times = store([(t,) for t in [0,.07,.12,.18,.27,.32]],'SCALAR')
rotations = store([(math.sin(a/2),0,0,math.cos(a/2)) for a in [0,-.35,-.46,-.37,-.06,0]],'VEC4')
clip = dict(name='Mappo_Shoot',samplers=[dict(input=times,output=rotations)],
            channels=[dict(sampler=0,target=dict(node=3,path='rotation'))])
material = dict(name='Sentinel',pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.85))
out = dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0,1,7,8])],
           nodes=nodes,animations=[clip],meshes=meshes,materials=[material],
           buffers=[dict(byteLength=len(data))],bufferViews=views,accessors=accessors)
header = json.dumps(out,separators=(',',':')).encode()
header += b' ' * (-len(header)%4)
chunks = struct.pack('<I4s',len(header),b'JSON')+header+struct.pack('<I4s',len(data),b'BIN\0')+data
Path(__file__).resolve().parent.parent.joinpath('mappo.glb').write_bytes(
    struct.pack('<4sII',b'glTF',2,len(chunks)+12)+chunks)
