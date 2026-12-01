#!/bin/bash
# Background image pipeline for coche.listoya.es (independent of the Claude session).
# 1) ComfyUI renders decorative scenes (local GPU) in parallel.
# 2) Codex renders signs / key scenes / lesson art; on ChatGPT Plus limits it
#    retries every hour until all jobs are done.
# After every Codex pass: rebuild the question bank, rebuild the web app, deploy.
# Logs: ~/coche-data/logs/
cd /home/seradmin/app_carne_de_conducir || exit 1
export PATH=/home/seradmin/.local/shim:$PATH
LOG=/home/seradmin/coche-data/logs
mkdir -p "$LOG"

deploy() {
  python3 tools/build_bank.py >> "$LOG/build.log" 2>&1
  /home/seradmin/flutter/bin/flutter build web --release --web-content-hash >> "$LOG/build.log" 2>&1 &&
  sudo -n rsync -a --delete --exclude robots.txt build/web/ /var/www/coche/ &&
  sudo -n chown -R www-data:www-data /var/www/coche &&
  (cd /var/www/coche && python3 /home/seradmin/app_carne_de_conducir/tools/cf_purge.py "" index.html flutter_bootstrap.js version.json >> "$LOG/build.log" 2>&1)
  echo "$(date '+%F %T') deployed" >> "$LOG/autopilot.log"
}

# decorative scenes on the local GPU, in the background
python3 tools/comfy_gen.py content/jobs_comfy.json content/scenes_raw >> "$LOG/comfy.log" 2>&1 &

while true; do
  left=$(python3 -c "
import json, os
J = json.load(open('content/jobs_codex.json'))
print(sum(1 for j in J if not os.path.exists('content/scenes_codex/' + j['id'] + '.jpg')))")
  echo "$(date '+%F %T') codex jobs left: $left" >> "$LOG/autopilot.log"
  [ "$left" -eq 0 ] && break
  python3 tools/codex_gen.py content/jobs_codex.json content/scenes_codex --parallel 3 < /dev/null >> "$LOG/codex.log" 2>&1
  deploy
  sleep 3600
done
wait
deploy
echo "$(date '+%F %T') all images done" >> "$LOG/autopilot.log"
