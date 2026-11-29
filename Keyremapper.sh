#!/bin/bash
#
# Keyremapper.sh
#
# 맥의 오른쪽 Command(⌘) 키를 F18 로 바꾸고, F18 을 한/영(입력 소스) 전환
# 단축키로 등록합니다. 재부팅 없이 바로 적용됩니다.
#
# Remaps the right Command (⌘) key to F18 on macOS and registers F18 as the
# input source switching shortcut. Takes effect immediately, no reboot needed.
#
# 사용법 / Usage (다운로드 없이 바로 실행 / run without downloading):
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)"
#   /bin/bash -c "$(curl -fsSL .../Keyremapper.sh)" -- --uninstall
#
# 파일로 받아서 실행해도 됩니다 / or as a file:
#   bash Keyremapper.sh [--uninstall | --status | --hotkey=previous | --no-hotkey]
#
# macOS 기본 bash(3.2)에서 동작하도록 작성했습니다.
#
set -euo pipefail

readonly VERSION="2.0.1"
readonly LABEL="com.github.amane1234.rcmd-f18"
readonly PLIST="/Library/LaunchAgents/$LABEL.plist"
readonly STATE_DIR="/Library/Application Support/RcmdF18"
readonly SELF_URL="https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh"

# 예전 버전(1.x)이 설치한 파일
readonly LEGACY_LABEL="userkeymapping"
readonly LEGACY_PLIST="/Library/LaunchAgents/userkeymapping.plist"
readonly LEGACY_SCRIPT="/Users/Shared/bin/userkeymapping"

# HID 사용 코드: 오른쪽 Command → F18 ("Keys HEX values.txt" 참고)
readonly SRC_HEX="0x7000000e7"
readonly DST_HEX="0x70000006d"
readonly SRC_DEC=$((SRC_HEX))   # hidutil --get 은 10진수로 보여 줌
readonly DST_DEC=$((DST_HEX))
readonly MAPPING="{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":$SRC_HEX,\"HIDKeyboardModifierMappingDst\":$DST_HEX}]}"

# 시스템 설정 > 키보드 > 키보드 단축키 > 입력 소스
#   60 = 이전 입력 소스 선택, 61 = 입력 메뉴에서 다음 소스 선택
# F18 값: 문자 없음(65535), 가상 키코드 79(kVK_F18), 기능 키 플래그(0x800000)
readonly HOTKEY_XML='<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>enabled</key>
	<true/>
	<key>value</key>
	<dict>
		<key>parameters</key>
		<array>
			<integer>65535</integer>
			<integer>79</integer>
			<integer>8388608</integer>
		</array>
		<key>type</key>
		<string>standard</string>
	</dict>
</dict>
</plist>'
readonly ACTIVATE="/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings"

ACTION="install"
HOTKEY="next"
UI_LANG=""

# ------------------------------------------------------------------ 언어
detect_lang() {
  local loc u
  if [[ $EUID -eq 0 ]]; then
    # curl ... | sudo bash 처럼 처음부터 root 로 실행된 경우: 화면 사용자의 언어
    u=$(stat -f%Su /dev/console 2>/dev/null || true)
    [[ -z $u || $u == root ]] && u=${SUDO_USER:-}
    if [[ -n $u && $u != root ]]; then
      loc=$(sudo -u "$u" defaults read -g AppleLocale 2>/dev/null || true)
    fi
  else
    loc=$(defaults read -g AppleLocale 2>/dev/null || true)
  fi
  case "${loc:-${LANG:-}}" in
    ko*) echo ko ;;
    *)   echo en ;;
  esac
}

# say "한국어" "English"
say() { if [[ $UI_LANG == ko ]]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }
ok()   { printf '  \033[32m✓\033[0m '; say "$@"; }
info() { printf '  - '; say "$@"; }
warn() { printf '  \033[33m!\033[0m ' >&2; say "$@" >&2; }
die()  { printf '\033[31m✗\033[0m ' >&2; say "$@" >&2; exit 1; }
step() { printf '\n\033[1m==> '; say "$@"; printf '\033[0m'; }

usage() {
  if [[ $UI_LANG == ko ]]; then
    cat <<EOF
Keyremapper $VERSION — 오른쪽 Command(⌘) 키를 F18(한/영 전환)으로

사용법: bash Keyremapper.sh [옵션]
   또는 /bin/bash -c "\$(curl -fsSL $SELF_URL)" -- [옵션]

  (옵션 없음)          설치: 오른쪽 ⌘ → F18, F18 을 입력 소스 전환 단축키로 등록
  --uninstall          삭제: 키 매핑 해제, 단축키를 원래대로 복원
  --status             현재 상태 확인
  --hotkey=next        "입력 메뉴에서 다음 소스 선택"에 F18 등록 (기본)
  --hotkey=previous    "이전 입력 소스 선택"에 F18 등록 (입력 소스가 3개 이상일 때 추천)
  --no-hotkey          단축키는 건드리지 않고 키 매핑만
  --lang=ko|en         메시지 언어
  -h, --help           도움말
EOF
  else
    cat <<EOF
Keyremapper $VERSION — Right Command (⌘) key to F18 (input source switch)

Usage: bash Keyremapper.sh [options]
   or  /bin/bash -c "\$(curl -fsSL $SELF_URL)" -- [options]

  (no option)          Install: right ⌘ → F18, and set F18 as the input source shortcut
  --uninstall          Uninstall: remove the mapping and restore the original shortcut
  --status             Show current status
  --hotkey=next        Set F18 for "Select next source in Input menu" (default)
  --hotkey=previous    Set F18 for "Select the previous input source"
  --no-hotkey          Only remap the key, leave shortcuts alone
  --lang=ko|en         Message language
  -h, --help           Show this help
EOF
  fi
}

parse_args() {
  local a
  for a in "$@"; do
    case $a in
      --uninstall)        ACTION="uninstall" ;;
      --status)           ACTION="status" ;;
      --hotkey=next)      HOTKEY="next" ;;
      --hotkey=previous)  HOTKEY="previous" ;;
      --no-hotkey)        HOTKEY="none" ;;
      --lang=ko)          UI_LANG="ko" ;;
      --lang=en)          UI_LANG="en" ;;
      -h|--help)          ACTION="help" ;;
      *)                  ACTION="help"; BAD_ARG=$a ;;
    esac
  done
}

hotkey_id() {
  case $HOTKEY in
    previous) echo 60 ;;
    *)        echo 61 ;;
  esac
}

# ------------------------------------------------------------------ 대상 사용자
# 화면에 로그인한 사용자. 없으면 sudo 를 실행한 사용자.
TUSER=""
TUID=""
find_user() {
  local u
  if [[ $EUID -ne 0 ]]; then
    TUSER=$(id -un)
    TUID=$(id -u)
    return 0
  fi
  u=$(stat -f%Su /dev/console 2>/dev/null || true)
  if [[ -z $u || $u == root || $u == loginwindow ]]; then
    u=${SUDO_USER:-}
  fi
  TUSER=$u
  if [[ -n $TUSER ]]; then
    TUID=$(id -u "$TUSER")
  fi
}

# 사용자의 로그인 세션 안에서 명령 실행 (환경설정 쓰기, 단축키 다시 읽기에 필요)
as_user() {
  if [[ $EUID -ne 0 ]]; then
    "$@"
  elif launchctl asuser "$TUID" /usr/bin/true 2>/dev/null; then
    launchctl asuser "$TUID" sudo -u "$TUSER" -H "$@"
  else
    sudo -u "$TUSER" -H "$@"
  fi
}

# ------------------------------------------------------------------ 단축키 (사용자 쪽)
# com.apple.symbolichotkeys 를 내보내서(export) 한 항목만 바꾼 뒤 다시 가져옴(import).
# 항목 이름이 "61" 같은 숫자라서 plutil 은 이를 배열 번호로 해석해 실패함.
# 그래서 사전 키를 그대로 다루는 PlistBuddy 를 사용.
# 인자: 동작(get|set) 번호 [값: plist XML 또는 ABSENT]
read -r -d '' USER_HOTKEY_SH <<'EOS' || true
set -eu
action=$1 id=$2 value=${3:-}
dom=com.apple.symbolichotkeys
pb=/usr/libexec/PlistBuddy
key=":AppleSymbolicHotKeys:$id"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
f=$tmp/hotkeys.plist
if ! defaults export "$dom" "$f" 2>/dev/null; then
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
    '<plist version="1.0"><dict/></plist>' >"$f"
fi
if ! "$pb" -c "Print :AppleSymbolicHotKeys" "$f" >/dev/null 2>&1; then
  "$pb" -c "Add :AppleSymbolicHotKeys dict" "$f"
fi
case $action in
  get)
    "$pb" -x -c "Print $key" "$f" 2>/dev/null || echo ABSENT
    ;;
  set)
    "$pb" -c "Delete $key" "$f" >/dev/null 2>&1 || true
    if [ "$value" != ABSENT ]; then
      printf '%s\n' "$value" >"$tmp/entry.plist"
      "$pb" -c "Add $key dict" -c "Merge $tmp/entry.plist $key" "$f"
    fi
    defaults import "$dom" "$f"
    ;;
esac
EOS

user_hotkey() {
  as_user /bin/bash -c "$USER_HOTKEY_SH" user_hotkey "$@"
}

# 바뀐 단축키를 로그아웃 없이 다시 읽게 함 (Apple 비공개 도구, 없으면 로그아웃 필요)
reload_hotkeys() {
  if [[ -x $ACTIVATE ]] && as_user "$ACTIVATE" -u >/dev/null 2>&1; then
    ok "단축키를 바로 적용했습니다" "Shortcut applied immediately"
  else
    warn "단축키를 바로 적용하지 못했습니다. 로그아웃 후 다시 로그인하세요" \
         "Could not apply the shortcut right away. Log out and log back in"
  fi
}

is_f18() {
  grep -q '<integer>79</integer>' <<<"$1" && grep -q '<true/>' <<<"$1"
}

# 단축키 값을 사람이 읽을 수 있게
describe_hotkey() {
  local xml=$1
  if [[ -z $xml || $xml == ERROR ]]; then
    say "읽지 못함" "could not read"
  elif [[ $xml == ABSENT ]]; then
    say "기본값 (변경한 적 없음)" "default (never changed)"
  elif is_f18 "$xml"; then
    say "F18 (켜짐)" "F18 (enabled)"
  elif grep -q '<false/>' <<<"$xml"; then
    say "꺼짐" "disabled"
  else
    say "다른 키" "another key"
  fi
}

backup_file() { echo "$STATE_DIR/hotkey-$1-$TUSER.plist"; }

# ------------------------------------------------------------------ 키 매핑
mapping_count() {
  hidutil property --get UserKeyMapping 2>/dev/null | grep -c HIDKeyboardModifierMappingSrc || true
}

mapping_active() {
  local cur
  cur=$(hidutil property --get UserKeyMapping 2>/dev/null || true)
  grep -q "MappingSrc = $SRC_DEC;" <<<"$cur" && grep -q "MappingDst = $DST_DEC;" <<<"$cur"
}

remove_legacy() {
  if [[ -f $LEGACY_PLIST ]]; then
    launchctl bootout "system/$LEGACY_LABEL" 2>/dev/null || true
    [[ -n $TUID ]] && launchctl bootout "gui/$TUID/$LEGACY_LABEL" 2>/dev/null || true
    rm -f "$LEGACY_PLIST"
    ok "예전 버전 서비스 제거: $LEGACY_PLIST" "Removed old version service: $LEGACY_PLIST"
  fi
  if [[ -f $LEGACY_SCRIPT ]] && grep -q 'hidutil property --set' "$LEGACY_SCRIPT"; then
    rm -f "$LEGACY_SCRIPT"
    rmdir /Users/Shared/bin 2>/dev/null || true
    ok "예전 버전 스크립트 제거: $LEGACY_SCRIPT" "Removed old version script: $LEGACY_SCRIPT"
  fi
}

write_agent() {
  local tmp
  tmp=$(mktemp)
  cat >"$tmp" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/hidutil</string>
        <string>property</string>
        <string>--set</string>
        <string>$MAPPING</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/dev/null</string>
</dict>
</plist>
EOF
  plutil -lint "$tmp" >/dev/null || { rm -f "$tmp"; die "plist 생성 오류" "Generated plist is invalid"; }
  install -m 644 -o root -g wheel "$tmp" "$PLIST"
  rm -f "$tmp"
}

# ------------------------------------------------------------------ 동작
do_install() {
  step "키 매핑: 오른쪽 ⌘ → F18" "Key mapping: right ⌘ → F18"
  remove_legacy

  local n
  n=$(mapping_count)
  if [[ $n -gt 0 ]] && ! { [[ $n -eq 1 ]] && mapping_active; }; then
    warn "이미 다른 키 매핑이 ${n}개 있습니다. hidutil 매핑은 하나로 덮어써집니다" \
         "There are $n existing key mappings. hidutil mappings will be replaced"
  fi

  # 로그인할 때마다 매핑을 다시 적용하는 LaunchAgent (모든 사용자)
  write_agent
  ok "로그인 시 자동 적용: $PLIST" "Applied at every login: $PLIST"

  # 지금 바로 적용
  hidutil property --set "$MAPPING" >/dev/null
  if [[ -n $TUID ]]; then
    launchctl bootout "gui/$TUID/$LABEL" 2>/dev/null || true
    launchctl bootstrap "gui/$TUID" "$PLIST" 2>/dev/null ||
      warn "현재 세션에 서비스를 등록하지 못했습니다 (다음 로그인부터 적용)" \
           "Could not load the agent in this session (it will load at next login)"
  fi
  if mapping_active; then
    ok "적용됨 — 재부팅할 필요 없습니다" "Active now — no reboot needed"
  else
    die "키 매핑을 적용하지 못했습니다" "Failed to apply the key mapping"
  fi

  [[ $HOTKEY == none ]] && return 0
  if [[ -z $TUSER ]]; then
    warn "로그인한 사용자를 찾지 못해 단축키는 건너뜁니다" "No logged-in user found; skipping the shortcut"
    return 0
  fi

  local id cur bk
  id=$(hotkey_id)
  if [[ $id == 61 ]]; then
    step "단축키: 입력 메뉴에서 다음 소스 선택 = F18 (사용자: $TUSER)" \
         "Shortcut: Select next source in Input menu = F18 (user: $TUSER)"
  else
    step "단축키: 이전 입력 소스 선택 = F18 (사용자: $TUSER)" \
         "Shortcut: Select the previous input source = F18 (user: $TUSER)"
  fi

  cur=$(user_hotkey get "$id") ||
    die "단축키 설정을 읽지 못했습니다. --no-hotkey 로 키 매핑만 설치할 수 있습니다" \
        "Could not read shortcut settings. Use --no-hotkey to install only the key mapping"

  # 처음 바꿀 때의 원래 값을 보관 (삭제할 때 복원).
  # 기록이 있는데 지금 값이 F18 이 아니면, 지난번 설치가 저장에 실패한 것이므로
  # (2.0.0 의 plutil 오류 등) 그 기록은 버리고 지금 값을 원래 값으로 다시 기록.
  bk=$(backup_file "$id")
  if [[ -f $bk ]] && ! is_f18 "$cur"; then
    rm -f "$bk"
  fi
  if [[ ! -f $bk ]]; then
    mkdir -p "$STATE_DIR"
    printf '%s\n' "$cur" >"$bk"
    info "원래 값 보관: $(describe_hotkey "$cur")" "Saved original value: $(describe_hotkey "$cur")"
  fi

  user_hotkey set "$id" "$HOTKEY_XML" ||
    die "단축키를 저장하지 못했습니다" "Could not save the shortcut"
  ok "F18 등록" "F18 registered"
  reload_hotkeys
}

do_uninstall() {
  step "키 매핑 해제" "Removing key mapping"
  remove_legacy
  if [[ -f $PLIST ]]; then
    [[ -n $TUID ]] && launchctl bootout "gui/$TUID/$LABEL" 2>/dev/null || true
    rm -f "$PLIST"
    ok "삭제: $PLIST" "Removed: $PLIST"
  fi
  if mapping_active; then
    if [[ $(mapping_count) -eq 1 ]]; then
      hidutil property --set '{"UserKeyMapping":[]}' >/dev/null
      ok "오른쪽 ⌘ 키가 원래대로 돌아왔습니다" "Right ⌘ key restored"
    else
      warn "다른 키 매핑도 함께 있어 그대로 둡니다. 재부팅하면 해제됩니다" \
           "Other key mappings exist, leaving them. They are cleared at reboot"
    fi
  fi

  [[ -z $TUSER ]] && return 0
  step "단축키 복원 (사용자: $TUSER)" "Restoring shortcut (user: $TUSER)"
  local id bk cur restored=0
  for id in 60 61; do
    bk=$(backup_file "$id")
    [[ -f $bk ]] || continue
    cur=$(user_hotkey get "$id" || echo ERROR)
    if [[ $cur == ERROR ]]; then
      warn "단축키 $id 를 읽지 못해 그대로 둡니다 (기록 보관: $bk)" \
           "Could not read shortcut $id, leaving it (backup kept: $bk)"
      continue
    fi
    if ! is_f18 "$cur"; then
      # 설치 후 사용자가 직접 바꿨거나 설치가 실패했던 경우: 건드리지 않음
      rm -f "$bk"
      info "단축키 $id 는 F18 이 아니어서 그대로 둡니다" "Shortcut $id is not F18, leaving it as is"
      continue
    fi
    if ! user_hotkey set "$id" "$(cat "$bk")"; then
      warn "단축키 $id 복원 실패 (기록 보관: $bk)" "Failed to restore shortcut $id (backup kept: $bk)"
      continue
    fi
    rm -f "$bk"
    restored=1
    ok "단축키 $id 복원" "Shortcut $id restored"
  done
  if [[ $restored -eq 1 ]]; then
    reload_hotkeys
  else
    info "복원할 단축키 기록이 없습니다" "No saved shortcut to restore"
  fi
  rmdir "$STATE_DIR" 2>/dev/null || true
}

do_status() {
  step "상태" "Status"
  if mapping_active; then
    ok "오른쪽 ⌘ → F18 적용 중" "Right ⌘ → F18 is active"
  else
    warn "키 매핑이 적용되어 있지 않습니다" "Key mapping is not active"
  fi
  if [[ -f $PLIST ]]; then
    ok "로그인 시 자동 적용: $PLIST" "Applied at login: $PLIST"
  else
    info "LaunchAgent 없음" "No LaunchAgent installed"
  fi
  [[ -f $LEGACY_PLIST ]] && warn "예전 버전이 남아 있습니다. 다시 설치하면 정리됩니다" \
                                 "Old version found. Reinstall to clean it up"
  if [[ -n $TUSER ]]; then
    local h60 h61
    h60=$(describe_hotkey "$(user_hotkey get 60 || echo ERROR)")
    h61=$(describe_hotkey "$(user_hotkey get 61 || echo ERROR)")
    info "이전 입력 소스 선택 (60): $h60" "Select the previous input source (60): $h60"
    info "입력 메뉴에서 다음 소스 선택 (61): $h61" "Select next source in Input menu (61): $h61"
  fi
}

# ------------------------------------------------------------------ 시작
# sudo 로 자기 자신을 다시 실행. 실행 방법마다 스크립트 내용을 얻는 곳이 다름:
#   bash Keyremapper.sh               → 파일 경로($0)
#   /bin/bash -c "$(curl ...)"        → 명령 문자열(BASH_EXECUTION_STRING)
#   curl ... | bash                   → 표준입력이라 다시 읽을 수 없으므로 한 번 더 내려받음
reexec_as_root() {
  local prompt=$1 src
  shift
  if [[ -n ${BASH_EXECUTION_STRING:-} ]]; then
    exec sudo -p "$prompt" /bin/bash -c "$BASH_EXECUTION_STRING" keyremapper ${1+"$@"}
  elif [[ -f $0 && $0 != bash && $0 != -bash && $0 != */bash ]]; then
    exec sudo -p "$prompt" /bin/bash "$0" ${1+"$@"}
  fi
  src=$(curl -fsSL "$SELF_URL") ||
    die "스크립트를 다시 내려받지 못했습니다. 'curl ... | sudo bash' 로 실행해 보세요" \
        "Could not download the script again. Try 'curl ... | sudo bash'"
  exec sudo -p "$prompt" /bin/bash -c "$src" keyremapper ${1+"$@"}
}

main() {
  BAD_ARG=""
  parse_args ${1+"$@"}
  [[ -n $UI_LANG ]] || UI_LANG=$(detect_lang)

  if [[ $ACTION == help ]]; then
    usage
    [[ -z $BAD_ARG ]] || die "알 수 없는 옵션: $BAD_ARG" "Unknown option: $BAD_ARG"
    exit 0
  fi

  [[ $(uname -s) == Darwin ]] || die "macOS 전용 스크립트입니다" "This script is for macOS only"
  command -v hidutil >/dev/null || die "hidutil 이 없습니다 (macOS 10.12 이상 필요)" "hidutil not found (macOS 10.12+ required)"

  # 상태 확인은 관리자 권한 없이, 설치/삭제는 sudo 로 다시 실행
  if [[ $ACTION != status && $EUID -ne 0 ]]; then
    local prompt
    prompt=$(say "관리자 권한이 필요합니다. 맥 로그인 암호를 입력하세요: " \
                 "Administrator privileges are required. Enter your password: ")
    reexec_as_root "$prompt" ${1+"$@"} "--lang=$UI_LANG"
  fi

  find_user
  case $ACTION in
    install)   do_install ;;
    uninstall) do_uninstall ;;
    status)    do_status ;;
  esac
  printf '\n'
}

# /bin/bash -c "$(curl ...)" --uninstall 처럼 '--' 를 빠뜨리면 첫 옵션이 $0 으로 들어감.
# 그대로 두면 옵션이 무시되고 설치가 실행되므로 옵션으로 되돌려 줌.
if [[ -n ${BASH_EXECUTION_STRING:-} && $0 == --?* ]]; then
  main "$0" ${1+"$@"}
else
  main ${1+"$@"}
fi
