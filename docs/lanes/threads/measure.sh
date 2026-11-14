#!/bin/bash
# Lane threads-ferry-2, review F8: how many points the conversation gets on screen. Prints the frame of each element in
# the session's top and bottom chrome and the reading height: from the lowest edge of the top chrome (the bar, the
# progress header, the switcher) to the top of the chips row (or the composer when there are no chips).
# The caller holds the simulator lock and has a session open (shot.sh ... SESSION=...).
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
idb ui describe-all --udid "$SIM" | python3 -c "
import json, sys
els = json.load(sys.stdin)
def lab(e): return (e.get('AXLabel') or '')
top_names = ('Claude\'s count', 'Conversation', 'Terminal', 'Facts', 'Show the terminal', 'Show the conversation', 'Status')
tops = [e for e in els if (lab(e).startswith(top_names) or e.get('type') == 'TabGroup' or (e.get('type') == 'Group' and 100 < e['frame']['y'] < 200 and e['frame']['height'] < 70)) and 0 <= e['frame']['y'] < 400]
nav = [e for e in els if e.get('type') in ('NavigationBar',) or lab(e) in ('Back',)]
bottoms = [e for e in els if lab(e).startswith(('Commands', 'Reply to Claude', 'Type at the Mac', 'Photo 1', 'Add a photo'))]
modebar = [e for e in els if lab(e) in ('Pad', 'Code', 'Keys')]
for e in tops + bottoms + modebar:
    f = e['frame']; print(f\"{(lab(e) or e.get('type'))[:40]:40s} y={f['y']:.0f} h={f['height']:.0f} bottom={f['y'] + f['height']:.0f}\")
top = max((e['frame']['y'] + e['frame']['height'] for e in tops), default=0)
bottom = min((e['frame']['y'] for e in bottoms), default=0)
print(f'reading area: {top:.0f} to {bottom:.0f} = {bottom - top:.0f} pt of {max(e[\"frame\"][\"y\"] + e[\"frame\"][\"height\"] for e in els):.0f}')
"
