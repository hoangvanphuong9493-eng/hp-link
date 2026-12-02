#!/bin/sh
# Chạy toàn bộ kiểm thử HP LINK: các bài Ruby (SketchUp giả) và kiểm tra giao diện.
# Dùng trước mỗi lần phát hành: tất cả phải qua.
cd "$(dirname "$0")/.." || exit 1
fail=0
for f in tests/*_test.rb; do
  out=$(ruby -Itests "$f" 2>&1 | grep "runs,")
  echo "$f: $out"
  echo "$out" | grep -q " 0 failures, 0 errors" || fail=1
done
if command -v node >/dev/null 2>&1; then node tests/ui_check.js || fail=1; fi
[ $fail -eq 0 ] && echo "TẤT CẢ QUA" || echo "CÓ LỖI"
exit $fail
