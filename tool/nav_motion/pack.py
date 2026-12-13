"""Pack the five monochrome, 240px, 15-frame AE exports. Usage: python tool/nav_motion/pack.py <Lottie directory>."""
import json
from pathlib import Path
import struct
import sys

KEYS = ['home', 'cloud', 'bookshelf', 'discover', 'more']


def sample(prop, frame):
    if not prop['a']:
        return prop['k']
    key = next(k for k in reversed(prop['k']) if k['t'] <= frame)
    assert key['h'] == 1
    return key['s']


def contours(layers, frame):
    for layer in layers:
        if not layer['ip'] <= frame < layer['op']:
            continue
        assert layer['ty'] == 4 and not layer.get('masksProperties')
        for shape in layer['shapes']:
            offset, scale = [0, 0], [100, 100]
            if shape['ty'] == 'fl':
                continue
            if shape['ty'] == 'gr':
                shape, fill, tr = shape['it']
                assert fill['ty'] == 'fl' and tr['ty'] == 'tr'
                assert tr['a']['k'] == [0, 0] and tr['r']['k'] == 0
                offset = sample(tr['p'], frame)
                scale = sample(tr['s'], frame)
            assert shape['ty'] == 'sh'
            path = sample(shape['ks'], frame)
            assert path['c']
            contour = bytearray(struct.pack('<H', len(path['v'])))
            for p, a, b in zip(path['v'], path['i'], path['o'], strict=True):
                coords = [round(p[k]*scale[k] + 100*offset[k]) for k in range(2)]
                coords.extend(round(v[k]*scale[k]) for v in (a, b) for k in range(2))
                contour.extend(struct.pack('<6h', *coords))
            yield contour


def main():
    out = bytearray(b'NAV1')
    for key in KEYS:
        data = json.loads((Path(sys.argv[1])/f'nav_{key}.json').read_text(encoding='utf-8-sig'))
        assert (data['w'], data['h'], data['fr'], data['ip'], data['op']) == (240, 240, 60, 0, 15)
        for frame in range(15):
            paths = list(contours(data['layers'], frame))
            assert paths
            out.extend(struct.pack('<H', len(paths)))
            for path in paths:
                out.extend(path)
    dest = Path(__file__).resolve().parents[2]/'asset'/'nav.frames'
    dest.write_bytes(out)
    print(dest, len(out), 'bytes')


if __name__ == '__main__':
    main()
