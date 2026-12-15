"""Vendor the used Korean UI and station glyphs from the official OFL font."""
from pathlib import Path
from hashlib import sha256
import sys
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

src=Path(sys.argv[1])
assert sha256(src.read_bytes()).hexdigest() == '194018e6b2b293a7964f037b25c0249ce1418bc9ab3c971060a03aa57861e252'
font=instantiateVariableFont(TTFont(src,recalcTimestamp=False),{'wght':400},inplace=True)
text=''.join(path.read_text(encoding='utf-8') for path in [
    *sorted(Path('lib').rglob('*.dart')),
    *sorted(Path('design').glob('*-stations.json')),
    Path('design/stage-difficulty.json'),
])
used=set(range(32,257))|set(range(0x1100,0x1200))|set(range(0x3131,0x318f))
used|={ord(c) for c in text if c.isprintable()}
opt=subset.Options()
opt.name_IDs=['*']
opt.recalc_timestamp=False
s=subset.Subsetter(options=opt)
s.populate(unicodes=sorted(used))
s.subset(font)
names={1:'Rail UI',2:'Regular',3:'LastTransfer-RailUI-Regular',4:'Rail UI Regular',
       6:'RailUI-Regular',16:'Rail UI',17:'Regular'}
for rec in font['name'].names:
    if rec.nameID in names:
        rec.string=names[rec.nameID].encode(rec.getEncoding())
font.save('assets/fonts/RailUI-Regular.ttf')
