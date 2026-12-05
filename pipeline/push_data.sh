#!/bin/sh
# Đẩy bản sao dữ liệu lên nhánh data (một commit duy nhất, ghi đè) rồi kiểm chứng trên GitHub.
#   sh push_data.sh OUT_DIR [THƯ_MỤC_TẠM]
# OUT_DIR chứa snap/ hist/ fund/ meta/ (*.json) do daily.py build tạo ra.
# Dòng cuối luôn là "GITHUB_OK <commit> ..." hoặc "GITHUB_FAIL <bước> ..." để tác vụ hằng ngày báo lại.
set -u
OUT=$(cd "$1" 2>/dev/null && pwd) || { echo "GITHUB_FAIL out_dir_missing $1"; exit 1; }
W=${2:-./ghdata}
REPO=${LB_REPO:-https://github.com/saigoneseecoffee/stockstudy}
try(){ "$@" && return 0; echo "thử lại sau 10 giây: $*" >&2; sleep 10; "$@"; }

rm -rf "$W"
try git clone -q --depth 1 --branch data "$REPO" "$W" || { echo "GITHUB_FAIL clone"; exit 1; }
n=0
for c in snap hist fund meta; do
  if [ -d "$OUT/$c" ]; then
    mkdir -p "$W/$c"
    for f in "$OUT/$c"/*.json; do [ -f "$f" ] && cp "$f" "$W/$c/" && n=$((n+1)); done
  fi
done
[ "$n" -gt 0 ] || { echo "GITHUB_FAIL no_files_in_out"; exit 1; }
cd "$W" || exit 1
for f in snap/*.json hist/*.json fund/*.json meta/*.json; do
  [ -f "$f" ] || continue
  python3 -c "import json,sys;json.load(open(sys.argv[1]))" "$f" 2>/dev/null || { echo "GITHUB_FAIL bad_json $f"; exit 1; }
done
git checkout -q --orphan fresh && git add -A \
  && git -c user.name="La Ban Co Phieu" -c user.email="baotran@saigonesee.com" commit -qm "Du lieu gia $(date -u +%F)" \
  || { echo "GITHUB_FAIL commit"; exit 1; }
L=$(git rev-parse HEAD)
try git push -q -f origin fresh:data || { echo "GITHUB_FAIL push"; exit 1; }
R=$(git ls-remote origin refs/heads/data | cut -f1)
D=$(python3 -c "import json;print(json.load(open('snap/US.json')).get('d',''), json.load(open('snap/VN.json')).get('d',''))" 2>/dev/null)
if [ "$R" = "$L" ]; then echo "GITHUB_OK $L files=$n snapUS/VN=$D"; else echo "GITHUB_FAIL verify remote=$R local=$L"; exit 1; fi
