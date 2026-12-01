import sys
from fontTools.ttLib import TTFont
src,dst,k=sys.argv[1],sys.argv[2],int(sys.argv[3])
f=TTFont(src); o=f["OS/2"]; h=f["hhea"]; k=round(k*f["head"].unitsPerEm/1000)
h.ascent+=k; h.descent+=k   # descent is negative: +k makes it smaller in magnitude
o.sTypoAscender+=k; o.sTypoDescender+=k
o.usWinAscent+=k; o.usWinDescent=max(0,o.usWinDescent-k)
f.save(dst)
