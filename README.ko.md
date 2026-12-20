<div align="center">

<img src="docs/images/icon.png" width="128" alt="Harbor 아이콘: 종이배">

# Harbor

**Claude Code와 Codex 세션 여러 개를 한 화면에서 실행하는, Orca의 가벼운 네이티브 macOS 버전입니다.**

[English](README.md) · 한국어

**[⬇ Mac용 Harbor 다운로드](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip)**

Apple 실리콘 · macOS 14 이상

</div>

![한 탭에서 에이전트 세션 다섯 개를 실행 중인 Harbor와 아래쪽의 대기 중인 세션](docs/images/ko/sessions.png)

Harbor는 Electron이나 웹뷰 없이 [Ghostty](https://ghostty.org)의 터미널 엔진을 Swift와 AppKit으로 감싸 만들었으며, 대기 상태에서 메모리 약 130MB, CPU 약 1%만 사용합니다. 모든 세션은 전용 tmux 서버에서 실행되므로 Harbor를 종료하거나 Mac을 재시동해도 멈추지 않습니다.

에이전트 여러 개를 동시에 운영하는 개인 사용자를 위해 설계했습니다. 세션은 프로젝트별 탭으로 자동 정리되고, 응답이 끝난 세션은 창 아래쪽에서 확인할 수 있으며, 음성 입력은 API 없이 Mac에서 처리됩니다.

## 설치

1. [`Harbor.zip`을 다운로드](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip)해 압축을 풀고 `Harbor.app`을 응용 프로그램 폴더로 옮기세요.
2. tmux를 설치하세요: `brew install tmux`
3. 공증받지 않은 앱이므로, 처음 실행할 때는 `Harbor.app`을 오른쪽 클릭해 '열기'를 선택하거나 `xattr -dr com.apple.quarantine /Applications/Harbor.app`을 실행하세요.
4. 음성 입력을 이용하려면 이 저장소의 `scripts/setup-voice.sh`를 한 번 실행하세요.

## 목차

- [설치](#설치)
- [세션](#세션)
- [대기 중인 세션](#대기-중인-세션)
- [새 세션 창](#새-세션-창)
- [파일 미리보기](#파일-미리보기)
- [오토메이션](#오토메이션)
- [장기 세션](#장기-세션)
- [할 일](#할-일)
- [음성 입력과 번역](#음성-입력과-번역)
- [설정과 단축키](#설정과-단축키)
- [빌드](#빌드)
- [동작 방식](#동작-방식)

## 세션

맨 위 줄에서 세션 `⌃1`, 오토메이션 `⌃2`, 장기 `⌃3`, 할 일 `⌃4` 화면으로 전환합니다. 오른쪽에는 Claude와 Codex 사용량이 표시됩니다.

- **탭당 다섯 칸.** `⇧⌘D`로 칸을 위아래로 나누면 한 탭에 최대 열 개의 세션을 둘 수 있습니다. 세션을 닫으면 뒤의 세션이 앞으로 이동하고, 나눈 칸에 세션이 하나만 남으면 다시 한 칸으로 합쳐집니다.
- **프로젝트별 탭 자동 정리.** 세션에서 Claude Code나 Codex가 시작되면 해당 프로젝트의 탭으로 이동하며, 탭이 가득 차면 같은 프로젝트의 탭이 새로 생성됩니다. 탭당 세션 수는 설정에서 변경할 수 있습니다.
- **재시동 후 복원.** 탭과 칸 위치, 진행 중이던 Claude Code·Codex 대화가 그대로 복원되며, 각 대화는 해당 탭을 처음 열 때 다시 시작됩니다.
- **여러 Claude 계정.** 설정에서 이 Mac의 Claude 로그인을 모두 확인하고 사용할 계정을 선택할 수 있습니다. 선택한 계정의 `CLAUDE_CONFIG_DIR`로 새 세션, 번역, 오토메이션, 사용량 표시가 실행되며, 이미 열린 세션은 시작할 때의 계정을 유지합니다. '계정 추가'를 누르면 새 세션에서 로그인하고, Orca에 등록된 계정은 처음 실행할 때 자동으로 가져옵니다.
- **Ghostty와 같은 화면.** 글꼴과 터미널 키는 Ghostty 설정을 따르고, 색상은 claude.ai 다크 테마와 같습니다.

## 대기 중인 세션

![탭 위의 패널로 연, 응답이 끝난 세션](docs/images/ko/waiting.png)

응답이 끝났거나 답이 필요한 세션은 창 아래쪽 막대에 표시되며, 노란 점은 에이전트가 질문을 남겼다는 뜻입니다. `⌘J`로 다음 세션을, `⌥1`–`⌥9`로 번호에 해당하는 세션을 엽니다. 세션은 현재 탭 위의 패널로 열리며, 그 자리에서 답하거나 `⌘W`로 닫거나 `⌘Enter`로 해당 탭으로 이동할 수 있습니다.

## 새 세션 창

![메시지, 붙여 넣은 이미지, 폴더, 에이전트가 표시된 새 세션 창](docs/images/ko/new-session.png)

Harbor 어디서든 `⌃Space`를 누르거나 빈 칸을 클릭하면 열립니다. 첫 메시지와 `⌃V`로 붙여 넣은 이미지를 입력한 뒤, `Tab`으로 폴더와 에이전트(Claude Code, Codex, 일반 터미널)를 선택합니다.

## 파일 미리보기

![세션에서 이미지 경로를 클릭해 옆에 표시한 화면](docs/images/ko/preview.png)

세션에 표시된 파일 경로를 클릭하면 오른쪽에 Quick Look으로 미리 보여 줍니다. 절대 경로, `~/`로 시작하는 경로, 세션 폴더 기준 상대 경로를 모두 인식하며, 끝에 `:줄 번호`가 붙은 경로도 지원합니다. 경로를 다시 클릭하거나 ×를 누르면 닫힙니다.

## 오토메이션

![용도별로 묶인 오토메이션 화면과 오른쪽의 최근 보고서](docs/images/ko/automations.png)

오토메이션은 지정한 시각과 요일에 해당 폴더에서 `claude -p`를 실행합니다. 백그라운드에서 내용을 확인하고 보고만 할 뿐, 파일을 수정하거나 게시하거나 외부로 발송하지 않습니다. 보고서의 첫 줄이 결과이며, 새 보고서는 대기 중인 세션에 표시됩니다.

`Enter`로 해당 실행의 대화를 새 세션에서 이어 가고, `R`로 즉시 실행하며, `N`으로 새 오토메이션을 추가합니다. Mac이 잠자기 상태여서 놓친 실행은 깨어날 때 한 번 실행됩니다.

## 장기 세션

![계속 실행 중인 세션이 표시된 장기 화면](docs/images/ko/long-term.png)

며칠씩 이어지는 작업은 `⌘L`로 탭에서 장기 화면으로 옮길 수 있습니다. 옮긴 세션은 계속 실행되며 대기 중인 세션에도 그대로 표시됩니다. `Enter`로 패널에서 열고, `⌘L`로 다시 탭으로 되돌립니다.

## 할 일

![프로젝트별 열과 날짜가 지정된 할 일 열이 있는 할 일 보드](docs/images/ko/todos.png)

Harbor는 자체 할 일 목록을 Mac에 저장합니다. 프로젝트마다 열이 하나씩 있고, 오른쪽 '예정' 열에서는 날짜가 지정된 할 일과 일주일 안에 실행될 오토메이션을 날짜순으로 확인할 수 있습니다. `Space`로 완료, `P`로 진행 중 표시, `Enter`로 수정하고, `S`로 해당 할 일에서 세션을 시작합니다.

![⌘N으로 내용, 프로젝트, 날짜를 지정해 할 일을 추가하는 화면](docs/images/ko/quick-todo.png)

`⌘N`으로 어디서든 할 일을 추가할 수 있습니다. 텍스트와 음성 입력, 붙여 넣은 이미지에 프로젝트와 날짜를 지정할 수 있으며, 날짜는 선택 사항으로 `12/24`, `2027-02-03`, `오늘`, `내일` 형식을 지원합니다.

## 음성 입력과 번역

- **음성 입력, 모든 앱에서 `⌥Space`.** 말하기를 시작할 때 커서가 있던 세션이 초록색으로 표시되며, 이후 커서를 옮겨도 받아 적은 텍스트는 그 세션에 입력됩니다. [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-8bit)가 MLX로 Mac에서 실행되므로 음성 데이터는 외부로 전송되지 않습니다. 모델(약 2.5GB)은 말하기를 시작할 때 메모리에 로드되고 20분 동안 사용하지 않으면 해제되며, 설정에서 항상 로드해 둘 수도 있습니다. Harbor 창이 열려 있으면 그 창의 입력란에 입력됩니다.
- **번역·다듬기, `⇧Tab`.** 선택한 텍스트를 Claude Code(기본 Sonnet)가 번역하거나 다듬습니다. macOS 내장 번역은 사용하지 않습니다.

## 설정과 단축키

![계정, 모델, 음성 입력, 단축키가 표시된 설정 화면](docs/images/ko/settings.png)

`⌘,`로 설정을 엽니다. 모든 단축키와 함께 Claude 계정, 화면 언어(English, 한국어), 번역 모델, 음성 입력, 탭당 세션 수를 변경할 수 있습니다. 화면 언어는 처음에 Mac의 언어 설정을 따릅니다.

| 동작 | 기본 단축키 |
| --- | --- |
| 새 세션 | `⌃Space` |
| 세션 닫기 | `⌘W` |
| 위아래로 나누기 | `⇧⌘D` |
| 장기로 보내기 / 빼기 | `⌘L` |
| 칸 사이 이동 | `⇧⌘←` `⇧⌘→` `⇧⌘↑` `⇧⌘↓` |
| 새 탭 / 다음 탭 / 이전 탭 | `⌘T` / `⇧⌘]` / `⇧⌘[` |
| 번호로 탭 열기 | `⌘1`–`⌘9` |
| 다음 대기 세션 | `⌘J` |
| 번호로 대기 세션 열기 | `⌥1`–`⌥9` |
| 화면 전환 | `⌃1` 세션 · `⌃2` 오토메이션 · `⌃3` 장기 · `⌃4` 할 일 |
| 할 일 추가 | `⌘N` |
| 선택한 글 번역 | `⇧Tab` |
| 음성 입력 | `⌥Space` |
| 설정 | `⌘,` |

## 빌드

빌드하려면 macOS 14 이상의 Apple 실리콘 Mac, Metal 툴체인이 설치된 Xcode, Homebrew의 `tmux`, `python3`, `uv`가 필요합니다.

```sh
xcodebuild -downloadComponent MetalToolchain   # 최초 한 번
scripts/build-engine.sh                        # Ghostty 1.4.0 엔진을 vendor/에 빌드 (최초 한 번)
scripts/setup-voice.sh                         # 로컬 음성 모델 설치 (최초 한 번)
scripts/build-app.sh                           # dist/Harbor.app 빌드
swift test                                     # 핵심 테스트 실행
```

빌드한 `dist/Harbor.app`을 `~/Applications`에 복사해 설치합니다. 음성 입력을 처음 사용할 때 macOS가 마이크 권한을 요청합니다.

## 동작 방식

- 모든 세션은 `~/Library/Application Support/Harbor/tmux.sock`의 전용 tmux 서버에서 실행되므로, Harbor를 종료해도 멈추지 않습니다.
- 상태는 같은 폴더에 저장됩니다: `workspace.json`(탭, 위치, 이름, 폴더, 대화), `settings.json`, `accounts.json`, `automations.json`, `todos.json`. 일반 셸의 출력은 재시동 후 복원되지 않습니다.
- 재시동 후 Claude Code 대화는 각 계정의 `sessions` 폴더(기본 계정은 `~/.claude/sessions`)에서, Codex 대화는 `~/.codex/state_5.sqlite`에서 찾습니다.
- Codex는 `~/.codex`에 저장된 로그인 하나를 사용합니다.
- 대기 중인 세션은 1.5초마다(Harbor가 백그라운드에 있을 때는 3초마다) 각 에이전트의 화면을 읽어 판단합니다. 메뉴가 열려 있거나 질문으로 끝난 응답은 답이 필요한 것으로 보고, 그 밖의 끝난 응답은 한 번 열면 목록에서 사라집니다.
- 탭을 정리할 때 워크트리는 원래 저장소와 같은 프로젝트로 취급합니다. 직접 옮긴 세션과 이름을 바꾼 탭은 자동 정리에서 제외됩니다.
- 사용량은 15분마다 Claude Code의 `/usage`와 Codex 앱 서버에서 가져옵니다.
- 할 일: 2026-12-20에 열려 있던 Linear 이슈를 한 차례 옮겨 왔으며, 각 항목에 이슈 번호가 남아 있습니다. Linear와는 동기화하지 않습니다.
- Handy(내장 음성 입력으로 대체하기 전까지): Harbor는 Handy의 로그로 녹음 시작 시점을 파악해, 그때 커서가 있던 세션으로 텍스트를 보냅니다. Handy의 로그 수준을 debug로 설정해야 합니다.

## 수정 위치

| 항목 | 위치 |
| --- | --- |
| 화면 | `Sources/Harbor/UI` |
| 단축키와 기본값 | `Sources/Harbor/Shortcuts/ShortcutAction.swift` |
| 번역 지침 | `Sources/Harbor/Assistant/AssistantProcess.swift` |
| 화면 문구 | `Sources/Harbor/App/Labels.swift` |
| 색상 | `Resources/theme.conf` |
| tmux 동작 | `Resources/tmux.conf` |
