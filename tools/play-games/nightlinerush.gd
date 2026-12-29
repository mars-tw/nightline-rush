# SPDX-License-Identifier: AGPL-3.0-only
const CAREER := "user://nightline-career-v1.json"

func snapshot(g) -> String:
	if g.busy or g.p.is_empty(): return ""
	var text := read_file(CAREER)
	if not parse(text).get("wins") is Dictionary: return ""
	return text

func local_stamp(g) -> String:
	return read_file(CAREER).sha256_text() + str(g.current)

func restore(g, text: String) -> bool:
	var p := parse(text)
	if g.busy or g.current not in ["settings","backup"] or not p.get("wins") is Dictionary or not p.get("cars") is Array or not numeric(p.get("version")) or int(p.version) not in [1,2]: return false
	# Existing import retains an undo copy, validates in deviceAction, and writes via AtomicFile.
	g.menu.restore(text)
	return true

