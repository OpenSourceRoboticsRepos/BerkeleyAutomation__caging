#!/bin/bash
# Headless demo: energy-bounded cage synthesis with a parallel-jaw gripper (gripper_type 0) on two example
# objects of data/caging/compound_gripper. geomview (CGAL::Geomview_stream, hard-wired in main.cpp) runs in Xvfb.
# PASS if the spaceship example yields >= 1 energy-bounded cage (row in *_synthesis_output.csv) with a positive
# energy lower bound and the PNG rendering is written.
set -u
D=/opt/caging/data/caging/compound_gripper
OUT=${RESULTS:-/results}
SAMPLES=${SAMPLES:-10000}
WIDTH=${WIDTH:-20}
mkdir -p "$OUT" && cd "$OUT"
SPACE=spaceship_nx_class_b1d143998961beda8cd849ea1f38d97e_clean_0
printf '%s\n%s\n' "$D/$SPACE" "$D/hook_driver" > objects.txt
cat > config.yaml <<EOC
extrusion: 10.0
bounding: 25.0
debug: true
random_grasps: false
close_grippers: false
samples: $SAMPLES
sampling_scale: 1.0
gripper_type: 0
gripper_radius: $WIDTH
gripper_path: $D/parallel_jaw
object_list: $OUT/objects.txt
EOC
echo "[demo] config:"; cat config.yaml
echo "[demo] running alpha (samples=$SAMPLES, jaw width=$WIDTH) ..."
start=$(date +%s)
timeout 900 xvfb-run -a -s "-screen 0 1280x1024x24" alpha "$OUT/config.yaml" "$OUT/" > alpha.log 2>&1
rc=$?
echo "[demo] alpha exit code $rc after $(( $(date +%s) - start )) s"
grep -E "Using object|Sampled poses|Created alpha shape|Filtering from|FOUND|DID NOT|best pose|largest delta|Cage check time" alpha.log | sed 's/^[^]]*] /  /'
pass=0
for obj in $SPACE hook_driver; do
  csv="$OUT/${obj}_synthesis_output.csv"
  n=$(( $(wc -l < "$csv" 2>/dev/null || echo 1) - 1 ))
  echo "[demo] $obj: $n energy-bounded cage(s)"
  if [ "$n" -gt 0 ]; then
    awk -F', ' 'NR>1{printf "    pose=(%s, %s, %s) energy_lower_bound=%s void_area=%s png=%s\n",$3,$4,$5,$6,$9,$16}' "$csv"
  fi
done
csv="$OUT/${SPACE}_synthesis_output.csv"
if [ $rc -eq 0 ] && [ -f "$csv" ] && awk -F', ' 'NR>1 && $6>0 {f=1} END{exit !f}' "$csv" && ls "$OUT"/${SPACE}_rot_*.png >/dev/null 2>&1; then
  pass=1
fi
[ $pass -eq 1 ] && echo "[demo] RESULT: PASS" || { echo "[demo] RESULT: FAIL"; tail -20 alpha.log; exit 1; }
