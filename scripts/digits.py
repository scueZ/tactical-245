"""Build monochrome BMFont atlases for the 240 px display."""
from pathlib import Path
import struct
import zlib

root = Path(__file__).resolve().parents[1] / 'resources/fonts'
# Outlines on a 20 by 44 grid. Subsequent contours cut holes.
glyphs = [
'3,0 17,0 20,3 20,41 17,44 3,44 0,41 0,3|7,6 13,6 13,38 7,38',
'3,0 15,0 15,44 8,44 8,6 3,6',
'0,3 3,0 17,0 20,3 20,15 8,38 20,38 20,44 0,44 0,38 13,14 13,6 7,6 7,15 0,15',
'0,3 3,0 17,0 20,3 20,18 17,21 20,24 20,41 17,44 3,44 0,41 0,31 7,31 7,38 13,38 13,25 6,25 6,19 13,19 13,6 7,6 7,13 0,13',
'10,0 17,0 6,29 12,29 12,21 18,21 18,29 20,29 20,35 18,35 18,44 12,44 12,35 0,35 0,29',
'0,0 20,0 20,6 7,6 7,17 17,17 20,20 20,41 17,44 3,44 0,41 0,32 7,32 7,38 13,38 13,23 0,23',
'3,0 17,0 20,3 20,12 13,12 13,6 7,6 7,17 17,17 20,20 20,41 17,44 3,44 0,41 0,3|7,23 13,23 13,38 7,38',
'0,0 20,0 20,6 9,44 2,44 13,6 0,6',
'3,0 17,0 20,3 20,18 17,21 20,24 20,41 17,44 3,44 0,41 0,24 3,21 0,18 0,3|7,6 13,6 13,18 7,18|7,24 13,24 13,38 7,38',
'3,0 17,0 20,3 20,41 17,44 3,44 0,41 0,32 7,32 7,38 13,38 13,27 3,27 0,24 0,3|7,6 13,6 13,21 7,21',
'0,10 8,10 8,18 0,18|0,26 8,26 8,34 0,34'
]

def chunk(kind, data):
    return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))

def build(name,w,h,gap):
    width = 11*(w+2)
    rows = [bytearray(width) for _ in range(h)]
    lines = [f'info face="{name}" size={h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
             f'common lineHeight={h} base={h} scaleW={width} scaleH={h} pages=1 packed=0',
             f'page id=0 file="{name}.png"', 'chars count=11']
    for i,shape in enumerate(glyphs):
        left = i*(w+2)
        size = w if i<10 else round(w*.4)
        lines.append(f'char id={48+i} x={left} y=0 width={size} height={h} xoffset=0 yoffset=0 xadvance={size+gap} page=0 chnl=15')
        for contour in shape.split('|'):
            points = [tuple(map(int,p.split(','))) for p in contour.split()]
            for j,row in enumerate(rows):
                y = (j+.5)*44/h
                edges = sorted(a+(y-b)*(c-a)/(d-b) for (a,b),(c,d) in zip(points,points[1:]+points[:1]) if (b>y)!=(d>y))
                for start,end in zip(edges[::2],edges[1::2]):
                    for x in range(round(start*w/20),round(end*w/20)):
                        row[left+x] ^= 255
    data = b''.join(b'\0'+b''.join(bytes([255,255,255,a]) for a in row) for row in rows)
    png = b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,h,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(data))+chunk(b'IEND',b'')
    (root/(name+'.png')).write_bytes(png)
    (root/(name+'.fnt')).write_text('\n'.join(lines)+'\n')

build('ClockDigits',21,44,4)
build('StepDigits',13,26,3)
