#!/bin/bash
#
# TerminalHotkey.sh
#
# Control + Command + T 를 누르면 새 터미널 창을 엽니다 (Ubuntu 의 Ctrl+Alt+T 처럼).
# Opens a new terminal window with Control + Command + T (like Ctrl+Alt+T on Ubuntu).
#
# Keyremapper.sh 로 오른쪽 Command 를 F18 로 바꿨다면 왼쪽 Command 로만 동작합니다.
# If Keyremapper.sh turned right Command into F18, only left Command triggers it.
#
# 작은 백그라운드 프로그램을 이 Mac 에서 직접 빌드해 로그인할 때 자동 실행합니다.
# macOS 의 전역 단축키 API(Carbon RegisterEventHotKey)를 써서
# 손쉬운 사용·입력 모니터링 권한이 필요 없습니다. 관리자 암호도 필요 없습니다.
#
# 사용법 / Usage:
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/TerminalHotkey.sh)"
#   ... -- --app=iTerm      다른 터미널 앱 사용 / use another terminal app
#   ... -- --status         상태 확인 / show status
#   ... -- --uninstall      삭제 / uninstall
#
# macOS 기본 bash(3.2)에서 동작하도록 작성했습니다.
#
set -euo pipefail

readonly VERSION="1.1.0"
readonly LABEL="com.github.amane1234.terminal-hotkey"
readonly APP_DIR="$HOME/Library/Application Support/TerminalHotkey"
readonly BIN="$APP_DIR/terminal-hotkey"
readonly PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
readonly LOG="$HOME/Library/Logs/terminal-hotkey.log"
readonly SELF_URL="https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/TerminalHotkey.sh"

ACTION="install"
TERM_APP="Terminal"
UI_LANG=""
BAD_ARG=""

# ------------------------------------------------------------------ 출력
detect_lang() {
  local loc
  loc=$(defaults read -g AppleLocale 2>/dev/null || true)
  case "${loc:-${LANG:-}}" in
    ko*) echo ko ;;
    *)   echo en ;;
  esac
}

say()  { if [[ $UI_LANG == ko ]]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }
ok()   { printf '  \033[32m✓\033[0m '; say "$@"; }
info() { printf '  - '; say "$@"; }
warn() { printf '  \033[33m!\033[0m ' >&2; say "$@" >&2; }
die()  { printf '\033[31m✗\033[0m ' >&2; say "$@" >&2; exit 1; }
step() { printf '\n\033[1m==> '; say "$@"; printf '\033[0m'; }

usage() {
  if [[ $UI_LANG == ko ]]; then
    cat <<EOF
TerminalHotkey $VERSION — Control + Command + T 로 새 터미널 창 열기

사용법: /bin/bash -c "\$(curl -fsSL $SELF_URL)" -- [옵션]
   또는 bash TerminalHotkey.sh [옵션]

  (옵션 없음)      설치
  --app=이름       열 터미널 앱 (기본: Terminal). 예: --app=iTerm, --app=Ghostty
  --status         상태 확인
  --uninstall      삭제
  --lang=ko|en     메시지 언어
  -h, --help       도움말
EOF
  else
    cat <<EOF
TerminalHotkey $VERSION — open a new terminal window with Control + Command + T

Usage: /bin/bash -c "\$(curl -fsSL $SELF_URL)" -- [options]
   or  bash TerminalHotkey.sh [options]

  (no option)      Install
  --app=NAME       Terminal app to open (default: Terminal). e.g. --app=iTerm, --app=Ghostty
  --status         Show status
  --uninstall      Uninstall
  --lang=ko|en     Message language
  -h, --help       Show this help
EOF
  fi
}

parse_args() {
  local a
  for a in "$@"; do
    case $a in
      --uninstall)  ACTION="uninstall" ;;
      --status)     ACTION="status" ;;
      --app=?*)     TERM_APP=${a#*=} ;;
      --lang=ko)    UI_LANG="ko" ;;
      --lang=en)    UI_LANG="en" ;;
      -h|--help)    ACTION="help" ;;
      *)            ACTION="help"; BAD_ARG=$a ;;
    esac
  done
}

# ------------------------------------------------------------------ 단축키 프로그램 (Swift)
# Control + Command + T 를 전역 단축키로 등록하고, 눌리면
# "open -a 앱 ~" 으로 홈 폴더에서 새 터미널 창을 엽니다.
# (폴더를 열게 하면 Terminal 이 이미 실행 중이어도 새 창이 열리고,
#  AppleScript 를 쓰지 않으므로 '자동화' 권한도 필요 없습니다.)
read -r -d '' SWIFT_SRC <<'SWIFT' || true
import AppKit
import Carbon

let appName = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Terminal"

func writeLog(_ message: String) {
    let stamp = ISO8601DateFormatter().string(from: Date())
    FileHandle.standardError.write("\(stamp) \(message)\n".data(using: .utf8)!)
}

func openTerminal() {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = ["-a", appName, NSHomeDirectory()]
    do {
        try task.run()
    } catch {
        writeLog("failed to open \(appName): \(error)")
    }
}

var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                              eventKind: UInt32(kEventHotKeyPressed))
let handlerStatus = InstallEventHandler(GetEventDispatcherTarget(), { (_, _, _) -> OSStatus in
    openTerminal()
    return noErr
}, 1, &eventType, nil, nil)
if handlerStatus != noErr {
    writeLog("InstallEventHandler failed: \(handlerStatus)")
    exit(1)
}

var hotKeyRef: EventHotKeyRef?
let hotKeyID = EventHotKeyID(signature: OSType(0x544D_4E4C), id: 1) // 'TMNL'
let status = RegisterEventHotKey(UInt32(kVK_ANSI_T),
                                 UInt32(controlKey | cmdKey),
                                 hotKeyID,
                                 GetEventDispatcherTarget(),
                                 0,
                                 &hotKeyRef)
if status != noErr {
    // 다른 앱이 이미 같은 단축키를 쓰는 경우 등. 다시 띄워도 소용없으므로 정상 종료.
    writeLog("ERROR: could not register Control+Command+T (OSStatus \(status)). Another app may already use it.")
    exit(0)
}
writeLog("registered Control+Command+T -> \(appName)")

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)   // Dock 아이콘, 메뉴 막대 없음
app.run()
SWIFT

# ------------------------------------------------------------------ 동작
# 앱이 설치되어 있는지 (open -R 은 Finder 창을 띄우므로 쓰지 않음)
app_exists() {
  local d
  for d in /System/Applications/Utilities /System/Applications /Applications/Utilities \
           /Applications "$HOME/Applications"; do
    [[ -d "$d/$1.app" ]] && return 0
  done
  [[ -n $(mdfind "kMDItemContentType == 'com.apple.application-bundle' && kMDItemFSName == '$1.app'" 2>/dev/null | head -n 1) ]]
}

agent_running() {
  launchctl print "gui/$(id -u)/$LABEL" 2>/dev/null | grep -q 'state = running'
}

write_plist() {
  mkdir -p "$(dirname "$PLIST")" "$(dirname "$LOG")"
  cat >"$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$BIN</string>
        <string>$TERM_APP</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>StandardErrorPath</key>
    <string>$LOG</string>
</dict>
</plist>
EOF
  plutil -lint "$PLIST" >/dev/null || die "plist 생성 오류" "Generated plist is invalid"
}

do_install() {
  step "확인" "Checking"
  if ! app_exists "$TERM_APP"; then
    die "'$TERM_APP' 앱을 찾을 수 없습니다. --app=이름 으로 지정하세요" \
        "App '$TERM_APP' not found. Specify it with --app=NAME"
  fi
  ok "터미널 앱: $TERM_APP" "Terminal app: $TERM_APP"

  if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
    warn "빌드에 Xcode 명령줄 도구가 필요합니다. 아래 명령으로 설치한 뒤 다시 실행하세요:" \
         "Xcode Command Line Tools are required to build. Install them and run again:"
    printf '\n    xcode-select --install\n\n' >&2
    exit 1
  fi
  ok "Swift 컴파일러: $(xcrun --find swiftc)" "Swift compiler: $(xcrun --find swiftc)"

  step "빌드" "Building"
  local tmp
  tmp=$(mktemp -d)
  printf '%s\n' "$SWIFT_SRC" >"$tmp/main.swift"
  if ! xcrun swiftc -O -swift-version 5 -o "$tmp/terminal-hotkey" "$tmp/main.swift" 2>"$tmp/build.log"; then
    cat "$tmp/build.log" >&2
    rm -rf "$tmp"
    die "빌드에 실패했습니다 (위 오류 메시지 참고)" "Build failed (see the errors above)"
  fi
  mkdir -p "$APP_DIR"
  install -m 755 "$tmp/terminal-hotkey" "$BIN"
  rm -rf "$tmp"
  ok "설치: $BIN" "Installed: $BIN"

  step "로그인 시 자동 실행 등록" "Registering to run at login"
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  write_plist
  : >"$LOG"
  launchctl bootstrap "gui/$(id -u)" "$PLIST" ||
    die "서비스를 등록하지 못했습니다" "Could not load the agent"
  ok "등록: $PLIST" "Loaded: $PLIST"

  # 단축키 등록 결과는 프로그램이 로그에 남김
  local tries=0
  while [[ $tries -lt 10 ]]; do
    grep -q 'registered\|ERROR' "$LOG" 2>/dev/null && break
    sleep 0.5
    tries=$((tries + 1))
  done
  if grep -q 'registered' "$LOG" 2>/dev/null; then
    ok "완료! Control + Command + T 를 눌러 보세요" "Done! Press Control + Command + T"
  elif grep -q 'ERROR' "$LOG" 2>/dev/null; then
    die "단축키를 등록하지 못했습니다. 다른 앱이 Control + Command + T 를 이미 쓰고 있을 수 있습니다" \
        "Could not register the shortcut. Another app may already use Control + Command + T"
  else
    warn "등록 결과를 확인하지 못했습니다. --status 로 확인하세요" \
         "Could not confirm the result. Check with --status"
  fi
}

do_uninstall() {
  step "삭제" "Uninstalling"
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  rm -f "$PLIST" "$BIN" "$LOG"
  rmdir "$APP_DIR" 2>/dev/null || true
  ok "Control + Command + T 단축키를 제거했습니다" "Removed the Control + Command + T shortcut"
}

do_status() {
  step "상태" "Status"
  if agent_running; then
    ok "실행 중" "Running"
  else
    warn "실행 중이 아닙니다" "Not running"
  fi
  if [[ -f $PLIST ]]; then
    local app
    app=$(/usr/libexec/PlistBuddy -c "Print :ProgramArguments:1" "$PLIST" 2>/dev/null || echo "?")
    info "터미널 앱: $app" "Terminal app: $app"
  else
    info "설치되어 있지 않습니다" "Not installed"
  fi
  if [[ -s $LOG ]]; then
    info "로그: $(tail -n 1 "$LOG")" "Log: $(tail -n 1 "$LOG")"
  fi
}

main() {
  parse_args ${1+"$@"}
  [[ -n $UI_LANG ]] || UI_LANG=$(detect_lang)
  if [[ $ACTION == help ]]; then
    usage
    [[ -z $BAD_ARG ]] || die "알 수 없는 옵션: $BAD_ARG" "Unknown option: $BAD_ARG"
    exit 0
  fi
  [[ $(uname -s) == Darwin ]] || die "macOS 전용 스크립트입니다" "This script is for macOS only"
  [[ $EUID -ne 0 ]] || die "sudo 없이 실행하세요. 내 계정에만 설치됩니다" \
                           "Run without sudo. It installs for your account only"
  case $ACTION in
    install)   do_install ;;
    uninstall) do_uninstall ;;
    status)    do_status ;;
  esac
  printf '\n'
}

# /bin/bash -c "$(curl ...)" --status 처럼 '--' 를 빠뜨리면 첫 옵션이 $0 으로 들어감
if [[ -n ${BASH_EXECUTION_STRING:-} && $0 == --?* ]]; then
  main "$0" ${1+"$@"}
else
  main ${1+"$@"}
fi
