# SPDX-License-Identifier: AGPL-3.0-only
"""Generate a lab-only screen capture pass on a separate COPY of the Godot app."""
from pathlib import Path
import sys
project=Path(sys.argv[1]).resolve()
if not project.is_relative_to(Path('.cache').resolve()):raise SystemExit('Use only in the scratch copy')
base=Path('app/main.gd').read_text('utf8')
old='''\tif meter.armed&&countdown<=0.&&meter.tick(world.vehicles,Time.get_ticks_usec()):
\t\tmeter.save()
\t\tif meter.lab:lab_readout();return'''
new='''\tif meter.lab&&loop_pass==2&&countdown<=0.:snap_loop_frame(Time.get_ticks_usec())
\tif meter.armed&&countdown<=0.&&meter.tick(world.vehicles,Time.get_ticks_usec()):
\t\tif meter.lab:done_pass();return
\t\tmeter.save()'''
assert base.count(old)==1
text=base.replace(old,new)+'\n'+Path('tools/lab-capture.gd.include').read_text('utf8')
(project/'main.gd').write_bytes(text.encode())
