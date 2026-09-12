"""D1: preserve all frames; admit only consecutive combat frames with one HUD draw."""
import argparse, csv, json, re
from pathlib import Path

def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))

def summarize(path):
    result, receipt = read(path / "result.json"), read(path / "receipt.json")
    def tsv(name):
        with (path / name).open() as f:
            return [{k: int(v) for k, v in row.items()} for row in csv.DictReader(f, delimiter="\t")]
    frames, hud = tsv("frames.tsv"), tsv("hud_frames.tsv")
    assert len(frames) == len(hud) == result["rows"]
    prefix = "draw.pillar.retained."
    required = ["draw.scene.pillar_scene"] + [prefix+x for x in ("total", "submit", "submit.producer", "static_redraw_frames", "inline_frames")]
    def is_valid(f, h):
        return f["valid"] and all(h[name+".n"] == 1 for name in required)
    valid = [(f, h) for f, h in zip(frames, hud) if is_valid(f, h)]
    def stats(rows):
        if not rows: return {"frames": 0}
        n = len(rows)
        values = {}
        for name in ("draw.scene.pillar_scene", prefix+"total", prefix+"submit", prefix+"submit.producer"):
            xs = [h[name+".total"] for _, h in rows]
            values[name] = {"mean_us": sum(xs)/n, "max_us": max(xs)}
        combined = [h["draw.scene.pillar_scene.total"]+h[prefix+"total.total"]+h[prefix+"submit.total"] for _, h in rows]
        values["combined"] = {"mean_us": sum(combined)/n, "max_us": max(combined)}
        return {"frames": n, "seconds":sum(f["delta_us"] for f,_ in rows)/1000000, "values": values,
                "static_redraw_percent": sum(h[prefix+"static_redraw_frames.total"] for _,h in rows)*100/n,
                "inline_percent": sum(h[prefix+"inline_frames.total"] for _,h in rows)*100/n}
    windows = {}
    for f,h in valid: windows.setdefault(f["elapsed_us"]//2000000, []).append((f,h))
    logs = (path/"stdout.log").read_text(encoding="utf-8",errors="replace").splitlines()
    begun = False
    events, times, log_windows = {}, {}, {}
    for line in logs:
        if "D1_MEASURE_BEGIN" in line: begun=True
        if "M7_LIVE_PROBE_END" in line: begun=False
        if not begun or "[BattlePerf-Samples]" not in line: continue
        window_events, window_times = {}, {}
        for label, total, peak, n in re.findall(r"([\w.]+) sum=(\d+) max=(\d+) n=(\d+)",line):
            if label.startswith(prefix):events[label]=events.get(label,0)+int(total)
            window_events[label] = {"sum":int(total), "max":int(peak), "n":int(n)}
        for label, avg, peak, n in re.findall(r"([\w.]+) avg=([\d.]+)us max=(\d+)us n=(\d+)",line):
            a=times.setdefault(label,{"total":0,"n":0,"max":0})
            a["total"]+=float(avg)*int(n);a["n"]+=int(n);a["max"]=max(a["max"],int(peak))
            window_times[label] = {"mean_us":float(avg), "max_us":int(peak), "n":int(n)}
        content = json.loads(line.split(" | content=",1)[1])
        log_windows[content["window"]] = {"content":content, "events":window_events, "times":window_times}
    # Join the actual BattlePerf window id, not an elapsed-time approximation.
    # Edge/serve/modal windows stay in the artifact, with their exclusion reason.
    joined = {}
    for f,h in zip(frames,hud):
        joined.setdefault(h.get("window",-1), []).append((f,h))
    combat_events = {}
    combat_windows = {}
    for window, detail in log_windows.items():
        pairs = joined.get(window, [])
        accepted = [(f,h) for f,h in pairs if is_valid(f,h)]
        expected = detail["times"].get("draw.scene.pillar_scene",{}).get("n",0)
        pure = bool(expected) and len(accepted) == expected == len(pairs)
        detail.update(recorded_frames=len(pairs), valid_frames=len(accepted), pure_combat=pure)
        if pure:
            combat_windows[window] = stats(accepted)
            for label, value in detail["events"].items():
                if label.startswith(prefix):combat_events[label]=combat_events.get(label,0)+value["sum"]
    summary={"path":str(path),"collection_complete":result["reason"]=="complete" and receipt["engine_exit"]==0 and not receipt.get("errors"),
             "performance_admitted":receipt.get("performance_admitted",False),
             "duration_sec": result.get("measurement_end_unix",0)-result.get("measurement_begin_unix",0),
             "all_frames":len(frames),"combat":stats(valid),"windows":{k:stats(v) for k,v in windows.items()},
             "battleperf_windows":log_windows,"pure_combat_windows":combat_windows,"events_pure_combat_windows":combat_events,
             "events_all_measurement_windows":events,
             "times_all_measurement_windows":{k:{"mean_us":v["total"]/v["n"],"max_us":v["max"],"n":v["n"]} for k,v in times.items() if v["n"]}}
    combat=summary["combat"]
    def equipped(snapshot):
        guardian = snapshot.get("guardian",{})
        return (guardian.get("active_pet_id")=="orosha" and not guardian.get("guardian_stowed",True)
                and set(snapshot.get("equipped_mythic_ids",[])) >= {"megingjord", "hermes_shoes", "sacred_laurel"})
    summary["loadout_verified"] = equipped(result.get("loadout_start",{})) and equipped(result.get("loadout_end",{}))
    summary["guardian_windows_verified"] = bool(combat_windows) and all(
        log_windows[w]["content"]["guardian"].get("enabled")
        and log_windows[w]["content"]["guardian"].get("summoned_calls",0)>0
        and log_windows[w]["content"]["guardian"].get("wrong_pet_calls",-1)==0 for w in combat_windows)
    summary["guardian_calls_pure_combat"] = {key:sum(log_windows[w]["content"]["guardian"].get(key,0) for w in combat_windows)
        for key in ("update_calls", "summoned_calls", "visible_calls", "wrong_pet_calls")}
    summary["diagnostic_thresholds_met"]=(summary["collection_complete"] and len(valid)>=1000 and summary["duration_sec"]>=120 and bool(combat_windows)
        and summary["loadout_verified"] and summary["guardian_windows_verified"]
        and combat["static_redraw_percent"]<=5 and combat["values"][prefix+"submit.producer"]["mean_us"]<=200
        and all(w["values"]["combined"]["mean_us"]<=1000 and w["values"][prefix+"submit.producer"]["mean_us"]<=200 and w["static_redraw_percent"]<=5 for w in combat_windows.values()))
    summary["thresholds_met"] = summary["diagnostic_thresholds_met"] and summary["performance_admitted"]
    return summary

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("leg",type=Path)
    args=parser.parse_args()
    result=summarize(args.leg)
    (args.leg/"analysis.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
    print(json.dumps({k:result[k] for k in ["path","collection_complete","performance_admitted","duration_sec","all_frames","combat","thresholds_met"]},indent=2))
    print("TOP_KEY_CHANGES",sorted(((k,v) for k,v in result["events_all_measurement_windows"].items() if ".key_changed." in k),key=lambda x:-x[1])[:16])
