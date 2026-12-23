"""Check and extract the embedded PNG originals. Never save changes to the opened .blend."""
from pathlib import Path
import hashlib
import sys
import bpy
import numpy as np


def main():
    root = Path(__file__).resolve().parent
    target = root.parents[1] / 'build/cosmos/packed'
    blend = Path(bpy.data.filepath).resolve()
    if blend != root / 'Ellipse-Atoll.blend':
        raise ValueError('Open Ellipse-Atoll.blend before running materials.py')
    target.mkdir(parents=True, exist_ok=True)
    pack = [im for im in bpy.data.images if im.packed_file]
    external = bpy.utils.blend_paths(absolute=True, packed=False)
    if external:
        raise ValueError(f'Unpacked dependencies: {external}')
    files = {}
    for image in pack:
        name = 'weather.png' if tuple(image.size) == (12288, 1792) else image.name
        assert name == Path(name).name and name.endswith('.png') and name not in files
        buf = image.packed_file.data
        assert buf.startswith(b'\x89PNG\r\n\x1a\n') and min(image.size)>0, name
        (target / name).write_bytes(buf)
        files[name] = hashlib.sha256(buf).hexdigest()

    scene = bpy.context.scene
    assert len(files) == 37
    assert len([ob for ob in scene.objects if 'atlas_no' in ob]) == 16
    assert len([ob for ob in scene.objects if 'r6_part' in ob]) == 81
    assert {ob['weather'] for ob in scene.objects if 'weather' in ob} == {'air','shadow','low','high'}
    assert len(scene.timeline_markers) == 74
    print(f'{len(files)} packed textures exported to {target}')

    if '--compare' in sys.argv:
        sources = root / 'sources'
        generated = target.parent
        for name, digest in files.items():
            if name == 'weather.png':
                continue
            if name in ('ancient.png', 'atoll.png', 'limestone.png'):
                path = sources / name
            elif name.startswith('belt') or name.startswith('sea'):
                path = generated / 'fields' / name
            else:
                path = generated / 'discs' / name
            if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError(f'Check source or encoder for {name}')
        # Weather is packed as a non-colour data texture by Blender.
        with np.load(generated / 'weather.npz') as data:
            w, h = 12288, 1792
            image = bpy.data.images.new('weather-test', w, h, alpha=False, float_buffer=False, is_data=True)
            image.colorspace_settings.name = 'Non-Color'
            pix = np.ones((h, w, 4), dtype='f')
            pix[:,:,0] = data['density']
            pix[:,:,1] = data['high']
            pix[:,:,2] = sum(np.roll(pix[:,:,0],n,axis=k) for n in (-3,3) for k in (0,1))*.25
            image.pixels.foreach_set(pix.ravel())
            image.update()
            del pix
            image.pack()
            if hashlib.sha256(image.packed_file.data).hexdigest() != files['weather.png']:
                raise ValueError('Check the weather field')
            bpy.data.images.remove(image)
        print('All materials match the packed scene.')


if __name__ == '__main__':
    main()
