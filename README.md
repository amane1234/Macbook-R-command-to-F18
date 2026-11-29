# 오른쪽 커맨드키를 한/영 전환키로 (F18)

맥의 **오른쪽 Command(⌘)** 키를 **F18** 키로 바꾸고, F18을 **한/영(입력 소스) 전환 단축키로 자동 등록**하는 스크립트입니다.

- 재부팅할 필요 없이 바로 적용됩니다.
- 시스템 설정에서 단축키를 직접 바꿀 필요가 없습니다.
- macOS 기본 도구(`hidutil`, `launchctl`, `defaults`, `plutil`)만 사용합니다. 별도 앱을 설치하지 않습니다.
- 메시지는 시스템 언어에 따라 한국어 또는 영어로 나옵니다.

[English below](#remap-right-command-to-f18-input-source-switch)

## 설치

터미널 앱을 열고 아래 명령 한 줄을 붙여넣습니다. 파일을 따로 내려받을 필요가 없습니다.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)"
```

맥 로그인 암호를 물어보면 입력합니다. 끝나면 바로 오른쪽 ⌘ 키로 한/영이 전환됩니다.

스크립트가 하는 일:

1. 오른쪽 ⌘ 키를 F18로 바꿉니다 (`hidutil`).
2. 로그인할 때마다 같은 설정이 다시 적용되도록 `/Library/LaunchAgents/com.github.amane1234.rcmd-f18.plist`를 설치합니다.
3. **시스템 설정 > 키보드 > 키보드 단축키 > 입력 소스 > 입력 메뉴에서 다음 소스 선택**을 F18로 바꿉니다.
   원래 쓰던 단축키는 보관해 두었다가 삭제할 때 복원합니다.

단축키가 바로 동작하지 않으면 로그아웃 후 다시 로그인하세요.
단축키를 바로 적용할 때 Apple의 비공개 도구(`activateSettings`)를 쓰는데, macOS 버전에 따라 동작하지 않을 수 있습니다.

### 옵션

옵션은 명령 끝에 `--` 를 붙이고 그 뒤에 씁니다.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" -- --hotkey=previous
```

| 옵션 | 설명 |
|---|---|
| (없음) | 설치 |
| `--status` | 현재 상태 확인 (관리자 암호 필요 없음) |
| `--uninstall` | 삭제: 키 매핑 해제, 단축키를 원래대로 복원 |
| `--hotkey=previous` | "입력 메뉴에서 다음 소스 선택" 대신 **"이전 입력 소스 선택"**에 F18 등록 |
| `--no-hotkey` | 단축키는 건드리지 않고 키 매핑만 설치 |
| `--lang=ko`, `--lang=en` | 메시지 언어 지정 |

입력 소스가 한국어와 ABC 두 개뿐이면 기본값(다음 소스 선택)으로 충분합니다.
일본어 등 입력 소스가 3개 이상이면 `--hotkey=previous`를 추천합니다. 마지막에 쓴 두 입력 소스 사이만 오갑니다.

## 확인

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" -- --status
```

```
==> 상태
  ✓ 오른쪽 ⌘ → F18 적용 중
  ✓ 로그인 시 자동 적용: /Library/LaunchAgents/com.github.amane1234.rcmd-f18.plist
  - 이전 입력 소스 선택 (60): 기본값 (변경한 적 없음)
  - 입력 메뉴에서 다음 소스 선택 (61): F18 (켜짐)
```

## 삭제

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" -- --uninstall
```

오른쪽 ⌘ 키가 원래대로 돌아오고, 입력 소스 단축키도 설치 전 상태로 복원됩니다.

### 파일로 받아서 실행하기

인터넷에서 받은 스크립트를 바로 실행하는 것이 꺼려지면, 파일로 받아 내용을 확인한 뒤 실행해도 됩니다.

```bash
curl -fsSLO https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh
```

```bash
bash Keyremapper.sh
```

`curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh | bash` 처럼 파이프로 실행해도 동작합니다.

## 예전 버전(1.x)에서 업데이트

새 스크립트로 설치하면 예전 버전이 만든 파일을 자동으로 정리합니다.

- `/Library/LaunchAgents/userkeymapping.plist`
- `/Users/Shared/bin/userkeymapping`

예전 버전은 로그인할 때마다 실행되는 스크립트를 `/Users/Shared/bin`에 두었습니다.
`/Users/Shared`는 모든 사용자가 쓸 수 있는 폴더라서, 다른 사용자가 그 스크립트를 바꿔치기할 수 있었습니다.
새 버전은 `hidutil` 명령을 LaunchAgent에 직접 넣어 별도 스크립트 파일을 쓰지 않습니다.

`Keyremapper_kr.sh`는 `Keyremapper.sh` 하나로 합쳤습니다. 시스템 언어가 한국어면 한국어로 안내합니다.

## 알아둘 점

- 오른쪽 ⌘ 키는 더 이상 Command 키로 동작하지 않습니다. 왼쪽 ⌘ 키는 그대로입니다.
- 키 매핑은 외장 키보드를 포함한 모든 키보드에 적용됩니다.
  블루투스 키보드를 다시 연결한 뒤 동작하지 않으면, 다시 로그인하거나 설치를 한 번 더 실행하세요.
- `hidutil` 매핑은 하나로 덮어써집니다. `hidutil`로 다른 키도 바꿔 쓰고 있었다면 설치할 때 경고가 나옵니다.
  (시스템 설정 > 키보드 > 보조 키에서 바꾼 설정은 영향을 받지 않습니다.)
- Karabiner-Elements 같은 키 매핑 앱과 함께 쓰면 서로 충돌할 수 있습니다.
- 다른 키로 바꾸고 싶다면 스크립트의 `SRC_HEX`, `DST_HEX` 값을 수정하세요. 키 값은 [Keys HEX values.txt](Keys%20HEX%20values.txt)에 있습니다.
  F18이 아닌 키를 쓰면 단축키 부분은 `--no-hotkey`로 건너뛰고 시스템 설정에서 직접 지정해야 합니다.

## 덤: Control + Command + T 로 터미널 열기 (Ubuntu 처럼)

Ubuntu의 Ctrl+Alt+T처럼 **Control + 왼쪽 Command + T**를 누르면 새 터미널 창이 열리게 합니다.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/TerminalHotkey.sh)"
```

- 관리자 암호가 필요 없습니다. 내 계정에만 설치됩니다.
- 손쉬운 사용이나 입력 모니터링 권한도 필요 없습니다. macOS의 전역 단축키 기능(`RegisterEventHotKey`)을 씁니다.
- 단축키를 기다리는 작은 프로그램을 이 Mac에서 직접 빌드합니다. 그래서 **Xcode 명령줄 도구**가 필요합니다.
  없으면 스크립트가 안내하니, `xcode-select --install`로 설치한 뒤 다시 실행하세요.
- Terminal이 이미 열려 있어도 홈 폴더에서 새 창이 열립니다.

| 옵션 | 설명 |
|---|---|
| `-- --app=iTerm` | 다른 터미널 앱 사용 (예: `iTerm`, `Ghostty`) |
| `-- --status` | 상태 확인 |
| `-- --uninstall` | 삭제 |

위의 Keyremapper로 오른쪽 Command를 F18로 바꿨다면 오른쪽 Command는 더 이상 Command가 아니므로 **왼쪽 Command로만** 동작합니다.
Keyremapper 없이 쓰면 오른쪽 Command + Control + T도 동작합니다(macOS 단축키는 왼쪽·오른쪽을 구분하지 않습니다).

Finder의 "사이드바에 추가"(Control + Command + T)보다 이 단축키가 먼저 동작합니다.
이전 버전(Control + Option + T)을 설치했다면 같은 명령을 다시 실행하면 바뀝니다.

## 출처

키 매핑 방법(`hidutil`로 `0x7000000e7`을 `0x70000006d`로 바꾸기)은 아래 블로그를 참고했습니다.

- https://juil.dev/mac-right-command-to-hangul/

---

# Remap Right Command to F18 (input source switch)

Remaps the **right Command (⌘)** key to **F18** on macOS and **sets F18 as the input source switching shortcut** automatically.

- Takes effect immediately. No reboot needed.
- No need to change the shortcut in System Settings by hand.
- Uses only built-in macOS tools (`hidutil`, `launchctl`, `defaults`, `plutil`).

## Install

Paste this one line into Terminal. No need to download a file first.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" --lang=en
```

Enter your password when asked. The right ⌘ key now switches input sources.

What it does:

1. Remaps right ⌘ to F18 with `hidutil`.
2. Installs `/Library/LaunchAgents/com.github.amane1234.rcmd-f18.plist` so the mapping is applied again at every login.
3. Sets **System Settings > Keyboard > Keyboard Shortcuts > Input Sources > Select next source in Input menu** to F18.
   The previous shortcut is saved and restored on uninstall.

If the shortcut does not work right away, log out and log back in.
The script uses Apple's private `activateSettings` tool to apply it immediately, which may not work on every macOS version.

### Options

Put options after `--` at the end of the command:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" -- --lang=en --hotkey=previous
```

| Option | Description |
|---|---|
| (none) | Install |
| `--status` | Show status (no password needed) |
| `--uninstall` | Remove the mapping and restore the original shortcut |
| `--hotkey=previous` | Use **"Select the previous input source"** instead of "Select next source in Input menu" |
| `--no-hotkey` | Only remap the key, leave shortcuts alone |
| `--lang=ko`, `--lang=en` | Message language |

With exactly two input sources the default is fine. With three or more, `--hotkey=previous` toggles between the last two.

## Uninstall

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh)" -- --lang=en --uninstall
```

To review the script before running it, download it with `curl -fsSLO https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/Keyremapper.sh` and run `bash Keyremapper.sh`.
Piping (`curl -fsSL ... | bash`) also works.

## Upgrading from 1.x

Installing the new script removes the files created by the old version
(`/Library/LaunchAgents/userkeymapping.plist`, `/Users/Shared/bin/userkeymapping`).
The old version ran a script from `/Users/Shared/bin` at every login. Since `/Users/Shared` is writable by all users,
another user could replace it. The new version puts the `hidutil` command directly in the LaunchAgent.

`Keyremapper_kr.sh` has been merged into `Keyremapper.sh`, which picks Korean or English from the system language.

## Notes

- The right ⌘ key no longer acts as Command. The left ⌘ key is unchanged.
- The mapping applies to all keyboards, including external ones. If it stops working after reconnecting
  a Bluetooth keyboard, log in again or run the installer once more.
- `hidutil` keeps a single mapping list, so other `hidutil` mappings are replaced (the installer warns you).
  Modifier key settings in System Settings are not affected.
- Key mapping apps such as Karabiner-Elements may conflict.
- To remap other keys, change `SRC_HEX` and `DST_HEX` in the script. See [Keys HEX values.txt](Keys%20HEX%20values.txt).

## Bonus: open a terminal with Control + Command + T (like Ubuntu)

Opens a new terminal window with **Control + left Command + T**, like Ctrl+Alt+T on Ubuntu.

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/amane1234/Macbook-R-command-to-F18/main/TerminalHotkey.sh)" -- --lang=en
```

- No password and no Accessibility or Input Monitoring permission needed. It installs for your account only
  and uses the macOS global hotkey API (`RegisterEventHotKey`).
- It builds a small helper on your Mac, so **Xcode Command Line Tools** are required (`xcode-select --install`).
- Opens a new window in your home folder even when Terminal is already running.
- Options: `-- --lang=en --app=iTerm` (another terminal app), `-- --lang=en --status`, `-- --lang=en --uninstall`.
- With Keyremapper installed, right Command is F18, so only left Command works. Without it, right Command works too
  (macOS hotkeys do not distinguish left and right).
- It takes precedence over Finder's "Add to Sidebar" (Control + Command + T).
- If you installed the earlier Control + Option + T version, run the same command again to switch.

## Source

The `hidutil` mapping (`0x7000000e7` → `0x70000006d`) is based on https://juil.dev/mac-right-command-to-hangul/
