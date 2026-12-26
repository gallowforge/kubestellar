#!/bin/bash
# Proof only, never part of the pull request. Checks the four scripts with bash 3.2, the version macOS ships as /bin/bash
# (B names the bash to use, M a folder with the four scripts from main).
# Runs nothing that changes the machine: syntax checks, --help and wrong arguments, and cuts of the fixed scripts.
B=${B:-/bin/bash}
M=${M:-"$RUNNER_TEMP/main"}; mkdir -p "$M"
S="create-kubestellar-demo-env.sh check_pre_req.sh create-kind-cluster-with-SSL-passthrough.sh setup-wsl-fedora.sh"
$B --version | head -1
fail=0
for f in $S; do
  [ -s "$M/$f" ] || curl -sSfL -o "$M/$f" "https://raw.githubusercontent.com/kubestellar/kubestellar/$MAIN_SHA/scripts/$f"
  $B -n "$M/$f" && echo "syntax ok, main: $f" || fail=1
  $B -n "scripts/$f" && echo "syntax ok, fix:  $f" || fail=1
done
echo "--- complete runs that change nothing, main against the fix, fed as bash <(...) and as a file"
cmp_run(){ f=$1; shift
  a=$($B <(cat "$M/$f") "$@" 2>&1; echo "exit $?"); b=$($B <(cat "scripts/$f") "$@" 2>&1; echo "exit $?")
  c=$($B "$M/$f" "$@" 2>&1 | sed "s#$M/##"; echo "exit ${PIPESTATUS[0]}"); d=$($B "scripts/$f" "$@" 2>&1 | sed "s#scripts/##"; echo "exit ${PIPESTATUS[0]}")
  if [ "$a" = "$b" ] && [ "$c" = "$d" ]; then echo "same: $f $* ($(echo "$a" | tail -1))"; else echo "DIFFERENT: $f $*"; echo "$a"; echo "$b"; echo "$c"; echo "$d"; fail=1; fi
}
cmp_run create-kubestellar-demo-env.sh --help
cmp_run create-kubestellar-demo-env.sh -h
cmp_run create-kubestellar-demo-env.sh --nope
cmp_run create-kubestellar-demo-env.sh --platform minikube
cmp_run check_pre_req.sh --help
cmp_run check_pre_req.sh --list
cmp_run check_pre_req.sh --nope
cmp_run check_pre_req.sh nope
cmp_run check_pre_req.sh make jq
cmp_run check_pre_req.sh -V brew go
cmp_run create-kind-cluster-with-SSL-passthrough.sh --help
cmp_run create-kind-cluster-with-SSL-passthrough.sh --nope
cmp_run create-kind-cluster-with-SSL-passthrough.sh --name
cmp_run setup-wsl-fedora.sh --help
cmp_run setup-wsl-fedora.sh --nope
echo "--- the reproduction from the pull request text"
$B <(head -n 48 "$M/create-kubestellar-demo-env.sh") --platform kind; echo "exit $?"
$B <(head -n 55 scripts/create-kubestellar-demo-env.sh) --platform kind; echo "exit $?"
echo "--- every cut of the fixed scripts at a line end: how many exit 0"
cuts(){ f=$1; shift; n=$(wc -l < "scripts/$f" | tr -d ' '); zero=""; z=0; i=1
  while [ $i -lt $n ]; do
    if $B <(head -n $i "scripts/$f") "$@" >/dev/null 2>&1; then z=$((z+1)); zero="$zero $i"; fi
    i=$((i+1))
  done
  brace=$(grep -n '^{$' "scripts/$f" | head -1 | cut -d: -f1)
  echo "$f: $((n-1)) cuts, exit 0 in $z, at lines:$zero (the group opens on line $brace)"
  for l in $zero; do [ "$l" -lt "$brace" ] || fail=1; done
}
cuts create-kubestellar-demo-env.sh --platform kind
cuts check_pre_req.sh kflex ocm helm kubectl docker kind
cuts create-kind-cluster-with-SSL-passthrough.sh --name kubeflex --port 9443
cuts setup-wsl-fedora.sh
echo "fail=$fail"; exit $fail
