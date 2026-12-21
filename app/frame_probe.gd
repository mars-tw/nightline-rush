# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# Wall times from actual frame completions. Never use simulation deltas or Movie Maker timing.
var enabled=false
var lab=false
var armed=false
var t0=0
var last=0
var intervals=PackedInt32Array()
var last_report={}
var cars=0
var peak_visible=0
var calls=0
var triangles=0
var dismiss=false
const WINDOW_US=16000000
const WARMUP_US=2000000

func clear():
	armed=false
	last=0
	t0=0

func start(grid):
	clear()
	if !enabled||grid.size()!=6||OS.has_feature("movie"):return
	for car in grid:
		if !car.get_meta("road_mesh",false):return
	cars=grid.size()
	peak_visible=0;calls=0;triangles=0
	intervals=PackedInt32Array()
	armed=true

func toggle():
	enabled=!enabled
	if !enabled:clear()

func tick(grid,now):
	if !armed:return false
	if !t0:t0=now
	if now-t0<WARMUP_US:return false
	if last&&now>last:intervals.append(now-last)
	last=now
	if intervals.size()%12==0:
		var count=0
		for v in grid:
			if v.visible:count+=1
		peak_visible=maxi(peak_visible,count)
		calls=maxi(calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		triangles=maxi(triangles,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	if intervals.size()<2||now-t0<WINDOW_US+WARMUP_US:return false
	var sorted=intervals.duplicate()
	sorted.sort()
	var total=0
	var long_frames=0
	for t in sorted:
		total+=t
		if t>33334:long_frames+=1
	last_report={"platform":OS.get_name(),"cars":cars,"peak_visible":peak_visible,"frames":sorted.size(),"seconds":total*.000001,
		"fps":1000000.*sorted.size()/total,"p95_ms":.001*sorted[ceili(sorted.size()*.95)-1],"worst_ms":.001*sorted[-1],
		"over_33ms":long_frames,"max_draws":calls,"max_primitives":triangles}
	armed=false
	return true

func save():
	if last_report.is_empty():return
	var file=FileAccess.open("user://last-six-car.json",FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(last_report))
	print("NL_SIX ",JSON.stringify(last_report))
