<div align="center">

<img src="docs/images/icon.png" width="128" alt="Harbor 아이콘: 종이배">

# Harbor

**Orca를 가볍게 다시 만든 네이티브 버전. Claude Code와 Codex 세션을 한꺼번에 여러 개 돌리는 macOS 터미널.**

[English](README.md) · 한국어

**[⬇ Mac용 Harbor 다운로드](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip)**

Apple 실리콘 · macOS 14 이상

</div>

![한 탭에서 에이전트 세션 다섯 개를 돌리는 Harbor, 아래에 대기 줄](docs/images/ko/sessions.png)

Harbor는 Orca가 하던 일을 훨씬 가볍게 합니다. Electron도 웹뷰도 없이 [Ghostty](https://ghostty.org)의 터미널 엔진을 Swift와 AppKit으로 감쌌고, 가만히 있을 때 메모리 약 130MB, CPU 약 1%를 씁니다. 세션마다 전용 tmux 서버에서 돌아가므로 Harbor를 끄거나 Mac을 다시 켜도 멈추지 않습니다. 에이전트 여러 개를 동시에 부리는 한 사람을 위해 만들었습니다. 세션은 프로젝트별 탭으로 알아서 모이고, 끝난 답은 아래에 줄을 서며, 음성 입력은 API 없이 Mac 안에서 돌아갑니다.

## 설치

1. [`Harbor.zip`을 받아](https://github.com/Yusang-park/harbor/releases/latest/download/Harbor.zip) 압축을 풀고 `Harbor.app`을 응용 프로그램 폴더로 옮깁니다.
2. tmux를 한 번 설치합니다: `brew install tmux`
3. 공증을 받지 않은 앱이라 처음 열 때 macOS가 막습니다. `Harbor.app`을 오른쪽 클릭해 열기를 누르거나, `xattr -dr com.apple.quarantine /Applications/Harbor.app`을 실행하세요.
4. 음성 입력을 쓰려면 이 저장소의 `scripts/setup-voice.sh`를 한 번 실행합니다.

## 목차

- [설치](#설치)
- [세션](#세션)
- [대기 줄](#대기-줄)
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

맨 위 줄에서 화면 네 개를 오갑니다. 세션 `⌃1`, 오토메이션 `⌃2`, 장기 `⌃3`, 할 일 `⌃4`입니다. 오른쪽에는 Claude와 Codex의 주간 사용량이 나옵니다.

- **탭마다 다섯 칸.** `⇧⌘D`로 칸을 위아래로 나누면 한 탭에 세션을 열 개까지 둘 수 있습니다. 세션을 닫으면 뒤의 세션이 앞으로 당겨지고, 나눈 칸에 하나만 남으면 다시 한 칸이 됩니다.
- **프로젝트별 탭은 알아서.** Claude Code나 Codex가 시작되면 그 세션은 프로젝트의 탭으로 옮겨집니다. 탭이 차면 같은 프로젝트의 탭이 하나 더 생깁니다. 한 탭에 모을 세션 수는 설정에서 정합니다.
- **그대로 저장.** 탭, 칸 위치, 돌던 Claude Code·Codex 대화가 다시 켠 뒤에도 돌아옵니다. 대화는 그 탭을 처음 열 때 다시 열립니다.
- **Claude 계정 여러 개.** 설정에 Claude 로그인이 모두 나오고, 고른 계정으로 새 세션, 번역, 오토메이션, 사용량 표시가 돕니다. 계정마다 `CLAUDE_CONFIG_DIR`가 따로 있습니다. 열려 있는 세션은 시작한 계정을 그대로 씁니다. "계정 추가"를 누르면 새 세션에서 로그인합니다. Orca에 있던 계정은 처음 켤 때 그대로 가져옵니다.
- **Ghostty와 같은 모양.** 글꼴과 터미널 키는 Ghostty 설정을 따르고, 색은 claude.ai 다크 테마와 같습니다.

## 대기 줄

![대기 줄에서 연 끝난 세션, 탭 위의 패널로 열림](docs/images/ko/waiting.png)

끝났거나 답이 필요한 세션이 아래에 줄을 섭니다. 노란 점은 에이전트가 무언가를 물었다는 뜻입니다. `⌘J`는 다음 세션을, `⌥1`–`⌥9`는 번호로 엽니다. 지금 탭 위에 패널로 열리며, 거기서 바로 답하거나 `⌘W`로 닫거나 `⌘Enter`로 그 탭으로 갈 수 있습니다.

## 새 세션 창

![메시지, 붙여 넣은 이미지, 폴더, 에이전트가 있는 새 세션 창](docs/images/ko/new-session.png)

Harbor 어디서든 `⌃Space`로 엽니다. 첫 메시지를 쓰고 `⌃V`로 이미지를 붙인 뒤, `Tab`으로 폴더와 에이전트를 고릅니다. 에이전트는 Claude Code, Codex, 그냥 터미널 중 하나입니다. 빈 칸을 눌러도 열립니다.

## 파일 미리보기

![세션에서 이미지 경로를 눌러 옆에 띄운 모습](docs/images/ko/preview.png)

세션에 나온 파일 경로를 누르면 오른쪽에 Quick Look으로 보여 줍니다. 절대 경로, `~/` 경로, 세션 폴더 기준 상대 경로 모두 되고 `:줄번호`가 붙어도 됩니다. 한 번 더 누르거나 ×를 누르면 닫힙니다.

## 오토메이션

![용도별로 묶인 오토메이션 화면, 오른쪽에 최근 보고](docs/images/ko/automations.png)

오토메이션은 정한 시각과 요일에 그 폴더에서 `claude -p`를 돌립니다. 백그라운드에서 돌고 살펴보고 보고만 할 뿐, 파일을 고치거나 게시하거나 무언가를 보내지 않습니다. 보고의 첫 줄이 결과이고, 새 보고는 대기 줄에 뜹니다. `Enter`는 그 실행의 대화를 새 세션으로 이어 열고, `R`은 지금 실행, `N`은 추가입니다. Mac이 잠든 사이에 놓친 실행은 깨어날 때 한 번 돕니다.

## 장기 세션

![계속 돌아가는 세션이 있는 장기 화면](docs/images/ko/long-term.png)

며칠씩 가는 작업은 `⌘L`로 탭에서 빼서 장기 화면으로 보냅니다. 계속 돌아가고 대기 줄에도 그대로 뜹니다. `Enter`로 패널에서 열고, `⌘L`로 다시 탭에 돌려보냅니다.

## 할 일

![프로젝트별 열과 날짜가 있는 할 일을 모은 열이 있는 할 일 보드](docs/images/ko/todos.png)

할 일은 Harbor가 Mac 안에 따로 저장합니다. 프로젝트마다 열이 하나씩 있고, 오른쪽 "예정" 열에는 날짜가 있는 할 일과 일주일 안에 돌 오토메이션이 날짜순으로 모입니다. `Space` 완료, `P` 진행 중 표시, `Enter` 고치기, `S` 그 할 일로 세션 시작입니다.

![⌘N으로 할 일 추가: 내용, 프로젝트, 날짜](docs/images/ko/quick-todo.png)

`⌘N`으로 어디서든 추가합니다. 글, 음성, 붙여 넣은 이미지, 프로젝트, 날짜를 넣을 수 있습니다. 날짜는 `12/24`, `2027-02-03`, `오늘`, `내일`처럼 쓰며, 없어도 됩니다.

## 음성 입력과 번역

- **음성 입력, 모든 앱에서 `⌥Space`.** 말하기를 시작할 때 커서가 있던 세션이 초록색으로 바뀌고, 그 뒤에 커서를 옮겨도 글은 그 세션으로 갑니다. [Qwen3-ASR 1.7B](https://huggingface.co/mlx-community/Qwen3-ASR-1.7B-8bit)가 MLX로 Mac 안에서 돌기 때문에 아무것도 밖으로 나가지 않습니다. 모델(약 2.5GB)은 말하기를 시작할 때 올라오고, 20분 동안 안 쓰면 메모리에서 내려갑니다. 설정에서 항상 올려 둘 수도 있습니다. 창이 열려 있으면 그 입력란에 받아 적습니다.
- **번역·다듬기, `⇧Tab`.** 끌어서 글을 고른 뒤 `⇧Tab`을 누르면 Claude Code(기본 Sonnet)가 번역하거나 다듬습니다. macOS 내장 번역은 쓰지 않습니다.

## 설정과 단축키

![모델, 음성 입력, 세션과 탭 단축키가 있는 설정 화면](docs/images/ko/settings.png)

`⌘,`로 설정을 엽니다. 단축키는 모두 바꿀 수 있고, 화면 언어(English, 한국어), 번역 모델, 음성 입력, 한 탭에 모을 세션 수도 여기서 정합니다. 언어는 처음에 Mac의 언어를 따릅니다.

| 동작 | 기본 단축키 |
| --- | --- |
| 새 세션 | `⌃Space` |
| 세션 닫기 | `⌘W` |
| 칸을 위아래로 나누기 | `⇧⌘D` |
| 장기로 보내기 / 빼기 | `⌘L` |
| 칸 사이 이동 | `⇧⌘←` `⇧⌘→` `⇧⌘↑` `⇧⌘↓` |
| 새 탭 / 다음 탭 / 이전 탭 | `⌘T` / `⇧⌘]` / `⇧⌘[` |
| 번호로 탭 열기 | `⌘1`–`⌘9` |
| 다음 대기 세션 | `⌘J` |
| 번호로 대기 세션 열기 | `⌥1`–`⌥9` |
| 화면 | `⌃1` 세션 · `⌃2` 오토메이션 · `⌃3` 장기 · `⌃4` 할 일 |
| 할 일 추가 | `⌘N` |
| 고른 글 번역 | `⇧Tab` |
| 음성 입력 | `⌥Space` |
| 설정 | `⌘,` |

## 빌드

macOS 14 이상의 Apple 실리콘 Mac, Metal 툴체인을 받은 Xcode, Homebrew의 `tmux`, `python3`, `uv`가 필요합니다.

```sh
xcodebuild -downloadComponent MetalToolchain   # 한 번만
scripts/build-engine.sh                        # Ghostty 1.4.0 엔진을 vendor/에 빌드 (한 번만)
scripts/setup-voice.sh                         # 로컬 음성 모델 설치 (한 번만)
scripts/build-app.sh                           # dist/Harbor.app 빌드
swift test                                     # 핵심 테스트 실행
```

`dist/Harbor.app`을 `~/Applications`에 복사합니다. 처음 음성 입력을 쓸 때 macOS가 마이크 권한을 묻습니다.

## 동작 방식

- 세션은 `~/Library/Application Support/Harbor/tmux.sock`의 전용 tmux 서버에서 돕니다. Harbor를 꺼도 세션은 멈추지 않습니다.
- 저장 파일도 같은 폴더에 있습니다. `workspace.json`(탭, 위치, 이름, 폴더, 대화), `settings.json`, `automations.json`, `todos.json`입니다. 그냥 셸의 출력은 다시 켠 뒤 복원되지 않습니다.
- 다시 켠 뒤 Claude Code 대화는 `~/.claude/sessions`에서, Codex 대화는 `~/.codex/state_5.sqlite`에서 찾습니다.
- 대기 줄은 1.5초마다 각 에이전트의 화면을 읽습니다. Harbor가 뒤에 있을 때는 그 절반으로 읽습니다. 메뉴가 열려 있거나 질문으로 끝난 답은 답이 필요한 것으로 보고, 나머지 끝난 답은 한 번 열면 줄에서 빠집니다.
- 세션을 탭으로 나눌 때 워크트리는 원래 저장소로 칩니다. 손으로 옮긴 세션과 이름을 바꾼 탭은 건드리지 않습니다.
- 사용량은 15분마다 Claude Code의 `/usage`와 Codex 앱 서버에서 읽습니다.
- 할 일: 열려 있던 Linear 이슈를 2026-12-20에 한 번 옮겨 왔고, 이슈 번호를 그대로 달고 있습니다. Linear와 동기화하지는 않습니다.
- Handy(내장 음성 입력으로 바꾸기 전까지): Harbor가 Handy의 로그를 보고 녹음 시작을 알아채, 그때 커서가 있던 세션으로 글을 보냅니다. Handy의 로그 수준이 debug여야 합니다.

## 바꾸는 곳

| 무엇 | 어디 |
| --- | --- |
| 화면 | `Sources/Harbor/UI` |
| 단축키와 기본값 | `Sources/Harbor/Shortcuts/ShortcutAction.swift` |
| 번역 지침 | `Sources/Harbor/Assistant/AssistantProcess.swift` |
| 문구 | `Sources/Harbor/App/Labels.swift` |
| 색 | `Resources/theme.conf` |
| tmux 동작 | `Resources/tmux.conf` |
