import HarborCore
import Foundation

enum Labels {
    /// The Korean words, or the English ones.
    static func pick(_ korean: String, _ english: String) -> String { Language.current == .korean ? korean : english }

    static var sessions: String { pick("세션", "Sessions") }
    static var newSession: String { pick("새 세션", "New session") }
    static var newTab: String { pick("새 탭", "New tab") }
    static var agent: String { pick("에이전트", "Agent") }
    static var emptySlot: String { pick("빈 칸", "Empty slot") }
    static var waiting: String { pick("대기", "Waiting") }
    static var automationsShort: String { pick("자동화", "Automations") }
    static var automationRunning: String { pick("실행 중", "Running") }
    static var automationNext: String { pick("다음", "Next") }
    static var automationNoneToday: String { pick("오늘 예정 없음", "Nothing scheduled today") }
    static var automationDoneToday: String { pick("오늘 실행 완료", "Done for today") }
    static func automationsToday(_ count: Int) -> String { pick("오늘 \(count)개", "\(count) today") }
    static func automationResults(_ count: Int) -> String { pick("새 결과 \(count)", "\(count) new") }
    static var next: String { pick("다음", "next") }
    static var noneWaiting: String { pick("대기 중인 세션 없음", "No sessions waiting") }
    static var listening: String { pick("듣는 중", "Listening") }
    static var dismiss: String { pick("무시", "Dismiss") }
    static var openFolder: String { pick("폴더 열기…", "Open folder…") }
    static var rename: String { pick("이름 변경…", "Rename…") }
    static var renameTab: String { pick("탭 이름 변경…", "Rename tab…") }
    static var closeSession: String { pick("세션 닫기", "Close session") }
    static var split: String { pick("위아래로 나누기", "Cut in two") }
    static var close: String { pick("닫기", "Close") }
    static var cancel: String { pick("취소", "Cancel") }
    static var save: String { pick("저장", "Save") }
    static var name: String { pick("이름", "Name") }
    static var closeQuestion: String { pick("이 세션을 닫을까요?", "Close this session?") }
    static var permissions: String { pick("권한", "Permissions") }
    static var permissionsLead: String {
        pick("세션 속 에이전트는 Mac 곳곳의 파일을 엽니다. 미리 허용해 두면 macOS가 매번 묻지 않습니다.",
             "Agents in your sessions open files all over your Mac. Allow these once, and macOS stops asking each time.")
    }
    static var fullDiskHint: String {
        pick("설정 열기를 누르면 Finder에 Harbor가 함께 표시됩니다. 목록에 Harbor가 없으면 끌어다 놓고 스위치를 켜세요.",
             "Open Settings also shows Harbor in Finder. If Harbor is not in the list, drag it in, then turn it on.")
    }
    static var allowed: String { pick("허용됨", "Allowed") }
    static var later: String { pick("나중에", "Later") }
    static func permissionTitle(_ kind: Permissions.Kind) -> String {
        switch kind {
        case .fullDisk: pick("전체 디스크 접근 권한", "Full Disk Access")
        case .microphone: pick("마이크", "Microphone")
        }
    }
    static func permissionDetail(_ kind: Permissions.Kind) -> String {
        switch kind {
        case .fullDisk: pick("다른 앱의 파일을 열 때 macOS가 묻지 않습니다.", "macOS no longer asks when other apps' files are opened.")
        case .microphone: pick("받아쓰기에 사용합니다.", "Used for dictation.")
        }
    }
    static func permissionAction(_ kind: Permissions.Kind) -> String {
        switch kind {
        case .fullDisk: pick("설정 열기", "Open Settings")
        case .microphone: pick("허용", "Allow")
        }
    }
    static var closeTab: String { pick("탭 닫기", "Close tab") }
    static var closeTabQuestion: String { pick("이 탭을 닫을까요?", "Close this tab?") }
    static func closeTabDetail(_ count: Int) -> String {
        pick("세션 \(count)개와 실행 중인 작업이 모두 종료됩니다.", "Its \(count) sessions close, and anything running in them stops.")
    }
    static var closeDetail: String { pick("실행 중인 작업도 함께 종료됩니다.", "Anything running in it stops too.") }
    static var nextTab: String { pick("다음 탭", "Next tab") }
    static var previousTab: String { pick("이전 탭", "Previous tab") }
    static var fullScreen: String { pick("전체 화면", "Full screen") }
    static var quit: String { pick("Harbor 종료", "Quit Harbor") }
    static var edit: String { pick("편집", "Edit") }
    static var copy: String { pick("복사", "Copy") }
    static var paste: String { pick("붙여넣기", "Paste") }
    static var cut: String { pick("잘라내기", "Cut") }
    static var selectAll: String { pick("모두 선택", "Select all") }
    static var undo: String { pick("실행 취소", "Undo") }
    static var view: String { pick("보기", "View") }
    static var settings: String { pick("설정", "Settings") }
    static var translate: String { pick("번역", "Translate") }
    static var translating: String { pick("번역 중", "Translating") }
    static var translateSelection: String { pick("선택한 글 번역", "Translate selection") }
    static var translateAndRevise: String { pick("번역과 수정", "Translate and rewrite") }
    static var requestHint: String { pick("수정할 내용을 입력하세요. 예: 더 짧게, 일본어로", "Say what to change, such as: shorter, in Japanese") }
    static var revise: String { pick("수정", "Rewrite") }
    static var insert: String { pick("입력창에 넣기", "Put in the prompt") }
    static var assistantStopped: String { pick("Claude Code가 응답하지 않았습니다. 로그인 상태를 확인하세요.", "Claude Code did not answer. Check that it is signed in.") }
    static var home: String { pick("홈", "Home") }
    static var terminal: String { pick("터미널", "Terminal") }
    static var fontSize: String { pick("글자 크기", "Font size") }
    static var sessionLimit: String { pick("한 탭에 모을 세션 수", "Sessions a tab collects") }
    static var moveToTab: String { pick("탭으로 이동", "Move to tab") }
    static var recording: String { pick("녹음 중", "Recording") }
    static var recordingEnd: String { pick("끝내기", "to stop") }
    static var voice: String { pick("음성 입력", "Dictation") }
    static var dictate: String { pick("말하기 시작 / 끝", "Start / stop speaking") }
    static var submitsDictation: String { pick("받아 적은 뒤 Enter", "Press Enter after dictation") }
    static var keepsVoiceModel: String { pick("음성 모델 항상 올려 두기 (2.5GB)", "Keep the voice model loaded (2.5 GB)") }
    static var transcribing: String { pick("받아 적는 중", "Transcribing") }
    static var voiceFailed: String { pick("음성 입력을 하지 못했습니다", "Dictation did not work") }
    static var voiceMicrophone: String { pick("마이크를 쓸 수 없습니다. 시스템 설정 > 개인정보 보호 및 보안 > 마이크에서 Harbor를 켜세요.", "Harbor cannot use the microphone. Turn Harbor on in System Settings > Privacy & Security > Microphone.") }
    static var voiceNotInstalled: String { pick("음성 모델이 설치되지 않았습니다. scripts/setup-voice.sh를 한 번 실행하세요.", "The voice model is not installed. Run scripts/setup-voice.sh once.") }
    static var voiceStopped: String { pick("음성 모델이 응답하지 않았습니다.", "The voice model did not answer.") }
    static var on: String { pick("켬", "On") }
    static var off: String { pick("끔", "Off") }
    static var back: String { pick("돌아가기", "Back") }
    static var goToTab: String { pick("탭에서 열기", "Open in tab") }
    static var model: String { pick("모델", "Model") }
    static var voiceModel: String { pick("받아쓰기 모델", "Dictation model") }
    static func voiceModelDetail(_ model: VoiceModel) -> String {
        switch model {
        case .qwen3Large: pick("가장 정확함 · 2.5GB", "Most accurate · 2.5 GB")
        case .qwen3Small: pick("가장 빠름 · 1.0GB", "Fastest · 1.0 GB")
        case .whisperTurbo: pick("다국어에 강함 · 1.6GB", "Strong in many languages · 1.6 GB")
        }
    }
    static func downloading(_ percent: Int) -> String { pick("다운로드 중 \(percent)%", "Downloading \(percent)%") }
    static var download: String { pick("다운로드", "Download") }
    static var voiceModelMissing: String { pick("설정에서 받아쓰기 모델을 먼저 다운로드하세요.", "Download a dictation model in Settings first.") }
    static var tabs: String { pick("탭", "Tabs") }
    static var tools: String { pick("도구", "Tools") }
    static var waitingSessions: String { pick("대기 중인 세션", "Waiting sessions") }
    static var dismissWaiting: String { pick("대기 무시", "Dismiss waiting") }
    static var nextWaiting: String { pick("다음 세션", "Next session") }
    static var openByNumber: String { pick("번호로 열기", "Open by number") }
    static var focusLeft: String { pick("왼쪽 칸", "Slot on the left") }
    static var focusRight: String { pick("오른쪽 칸", "Slot on the right") }
    static var focusUp: String { pick("위 칸", "Slot above") }
    static var focusDown: String { pick("아래 칸", "Slot below") }
    static var pressNewKeys: String { pick("새 키를 누르세요 · Delete 해제", "Press the new keys · Delete clears") }
    static var none: String { pick("없음", "None") }
    static var restore: String { pick("기본값", "Defaults") }
    static var restoreDetail: String { pick("단축키를 처음 상태로 되돌리기", "Put every shortcut back as it was") }
    static var shortcutInvalid: String { pick("⌘, ⌥, ⌃ 중 하나를 함께 누르세요. ⌘1–9와 ⌥1–9는 바꿀 수 없습니다.", "Hold ⌘, ⌥ or ⌃ as well. ⌘1–9 and ⌥1–9 cannot be changed.") }

    static var automations: String { pick("자동화", "Automations") }
    static var longTerm: String { pick("장기", "Long-term") }
    static var todo: String { pick("할 일", "Todos") }
    static var toggleSidebar: String { pick("사이드바 열기·닫기", "Show or hide the sidebar") }
    static var upNext: String { pick("다음", "Up next") }
    static var switchTab: String { pick("탭", "Tab") }
    static let claude = "Claude"
    static let codex = "Codex"
    static let claudeCode = "Claude Code"
    static var shell: String { pick("터미널", "Terminal") }
    static var newTodo: String { pick("할 일 추가", "Add todo") }
    static var editTodo: String { pick("할 일 고치기", "Edit todo") }
    static var dueDay: String { pick("날짜", "Day") }
    static var dueHint: String { pick("12/24, 내일 · 없으면 비움", "12/24, tomorrow · leave empty for none") }
    static var dueInvalid: String { pick("날짜는 12/24나 내일처럼 적으세요.", "Write the day like 12/24 or tomorrow.") }
    static var todoFields: String { pick("프로젝트 · 날짜", "project · day") }
    static var doing: String { pick("진행 중", "In progress") }
    static var markDoing: String { pick("진행 중 표시", "Mark in progress") }
    static var stopDoing: String { pick("진행 중 해제", "Clear in progress") }
    static var toggleLongTerm: String { pick("장기로 보내기 / 빼기", "Move to long-term / back") }
    static var folder: String { pick("폴더", "Folder") }
    static var otherFolder: String { pick("다른 폴더…", "Other folder…") }
    static var slot: String { pick("들어갈 자리", "Goes to") }
    static var newTabSlot: String { pick("새 탭", "New tab") }
    static var start: String { pick("시작", "Start") }
    static var change: String { pick("폴더 · 에이전트 변경", "folder · agent") }
    static var pasteImage: String { pick("이미지 붙여넣기", "Paste image") }
    static var firstMessage: String { pick("첫 메시지 (비워 두면 바로 시작)", "First message (leave empty to start right away)") }
    static var todoHint: String { pick("할 일을 적으세요", "Write the todo") }
    static var project: String { pick("프로젝트", "Project") }
    static var add: String { pick("추가", "Add") }
    static var projectChange: String { pick("프로젝트 변경", "Change project") }
    static var move: String { pick("이동", "Move") }
    static var openSession: String { pick("세션 열기", "Open session") }
    static var runNow: String { pick("지금 실행", "Run now") }
    static var running: String { pick("실행 중", "Running") }
    static var newAutomation: String { pick("새 자동화", "New automation") }
    static var editAutomation: String { pick("편집", "Edit") }
    static var delete: String { pick("삭제", "Delete") }
    static var deleteQuestion: String { pick("이 자동화를 지울까요?", "Delete this automation?") }
    static var deleteDetail: String { pick("지난 실행 기록도 함께 지워집니다.", "Its past runs are deleted too.") }
    static var result: String { pick("결과", "Result") }
    static var schedule: String { pick("일정", "Schedule") }
    static var lastRun: String { pick("마지막 실행", "Last run") }
    static var previousRuns: String { pick("이전 실행", "Earlier runs") }
    static var never: String { pick("아직 없음", "Not yet") }
    static var noAutomations: String { pick("자동화가 없습니다. N을 눌러 추가하세요.", "No automations yet. Press N to add one.") }
    static var group: String { pick("분류", "Group") }
    static var time: String { pick("시각", "Time") }
    static var days: String { pick("요일", "Days") }
    static var everyDay: String { pick("매일", "Every day") }
    static var repeats: String { pick("일정", "Runs") }
    static var repeating: String { pick("반복", "Repeating") }
    static var openInBrowser: String { pick("브라우저에서 열기", "Open in browser") }
    static var iOSSimulator: String { pick("iOS 시뮬레이터", "iOS Simulator") }
    static var noSimulator: String { pick("표시할 기기가 없습니다. iOS 시뮬레이터를 켜거나 Android 에뮬레이터를 만드세요.", "No device to show. Start an iOS Simulator or create an Android emulator first.") }
    static var deviceStarting: String { pick("기기를 켜는 중입니다. 처음 켤 때는 30초쯤 걸립니다.", "Starting the device. The first start takes about 30 seconds.") }
    static var emulatorNoControl: String { pick("이 에뮬레이터는 Harbor 밖에서 제어 포트(gRPC) 없이 켜져 있어 화면을 받을 수 없습니다. 끄기(⌘W)로 끈 뒤 이 탭을 다시 누르면 Harbor가 켭니다.", "This emulator was started outside Harbor without its control port (gRPC), so its screen cannot be shown. Turn it off (⌘W), then pick this tab again and Harbor starts it.") }
    static var emulatorNotStarted: String { pick("에뮬레이터를 켜지 못했습니다. Android SDK와 Harbor의 Python 환경을 확인하세요.", "The emulator could not be started. Check the Android SDK and Harbor's Python environment.") }
    static var simulatorNotShown: String { pick("이 시뮬레이터의 화면을 받지 못했습니다.", "This simulator's screen could not be shown.") }
    static var turnOffDevice: String { pick("끄기", "Turn off") }
    static var moveToPreviousTab: String { pick("세션을 이전 탭으로 옮기기", "Move session to previous tab") }
    static var moveToNextTab: String { pick("세션을 다음 탭으로 옮기기", "Move session to next tab") }
    static var showSimulator: String { pick("시뮬레이터 보기", "Show simulator") }
    static var copied: String { pick("경로를 복사했습니다", "Path copied") }
    static var once: String { pick("한 번", "Once") }
    static var onceHint: String { pick("12/24, 내일", "12/24, tomorrow") }
    static var toAutomation: String { pick("자동화로 넘기기", "Hand to automation") }
    static var instruction: String { pick("할 일 설명", "What to do") }
    static var instructionHint: String { pick("예: 앱스토어 심사 상태를 확인하고 바뀐 점만 알려줘", "Such as: check the App Store review status and tell me only what changed") }
    static var timeInvalid: String { pick("시각은 09:00처럼 적으세요.", "Write the time like 09:00.") }
    static var nameMissing: String { pick("이름과 할 일 설명을 적으세요.", "Write a name and what to do.") }
    static var weekdayNames: [String] { Language.current == .korean ? ["일", "월", "화", "수", "목", "금", "토"] : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"] }
    static var state: String { pick("현재 상태", "Now") }
    static var period: String { pick("기간", "Running for") }
    static var lastActivity: String { pick("마지막 활동", "Last activity") }
    static var noLongTerm: String { pick("장기 세션이 없습니다. 세션에서 ⌘L을 누르면 이곳으로 옵니다.", "No long-term sessions. Press ⌘L in a session to move it here.") }
    static var sendBack: String { pick("탭으로 돌려보내기", "Send back to tab") }
    static var done: String { pick("완료", "Done") }
    static var needsAnswer: String { pick("답변 필요", "Needs answer") }
    static var report: String { pick("보고", "Report") }
    static var startSession: String { pick("세션 시작", "Start session") }
    static var scheduled: String { pick("예정", "Scheduled") }
    static var language: String { pick("언어", "Language") }
    static var languageDetail: String { pick("화면 언어 (바꾸면 Harbor가 다시 열립니다)", "Screen language (Harbor opens again)") }
    static var claudeAccounts: String { pick("Claude 계정", "Claude accounts") }
    static var accountDetail: String { pick("새로 여는 세션, 번역, 자동화, 사용량이 고른 계정을 씁니다. 열려 있는 세션은 그대로입니다.", "New sessions, translation, automations and usage use the chosen account. Open sessions keep theirs.") }
    static var inUse: String { pick("사용 중", "In use") }
    static var use: String { pick("쓰기", "Use") }
    static var addAccount: String { pick("계정 추가", "Add account") }
    static var addAccountDetail: String { pick("새 세션에서 로그인합니다", "Signs in from a new session") }
    static var notSignedIn: String { pick("로그인 전", "Not signed in") }
    static var remove: String { pick("빼기", "Remove") }
    static var now: String { pick("지금", "now") }
    static var today: String { pick("오늘", "Today") }
    static var tomorrow: String { pick("내일", "Tomorrow") }
    static var allDay: String { pick("종일", "All day") }
    static var noTodos: String { pick("할 일이 없습니다.", "Nothing to do.") }
    static func saveQuestion(_ name: String) -> String { pick("“\(name)”의 변경 내용을 저장할까요?", "Save changes to “\(name)”?") }
    static func saveAllQuestion(_ count: Int) -> String { pick("파일 \(count)개의 변경 내용을 저장할까요?", "Save changes to \(count) files?") }
    static var saveDetail: String { pick("저장하지 않으면 변경 내용이 사라집니다.", "Changes you do not save are lost.") }
    static var doNotSave: String { pick("저장 안 함", "Do not save") }
    static func fileChanged(_ name: String) -> String { pick("“\(name)” 파일이 편집하는 동안 변경되었습니다.", "“\(name)” changed while you were editing it.") }
    static var fileChangedDetail: String {
        pick("덮어쓰면 파일의 새 내용이, 새 내용을 불러오면 편집한 내용이 사라집니다.", "Overwriting loses what is new in the file. Loading it loses your edits.")
    }
    static var overwrite: String { pick("덮어쓰기", "Overwrite") }
    static var loadChanged: String { pick("새 내용 불러오기", "Load the file") }
    static func fileNotSaved(_ name: String) -> String { pick("“\(name)” 파일을 저장하지 못했습니다.", "“\(name)” could not be saved.") }
    static var openInFinder: String { pick("Finder에서 보기", "Show in Finder") }
    static var noProject: String { pick("프로젝트 없음", "No project") }

    static func shortUsage(_ letter: String, _ window: UsageMeter.Window) -> String { window == .fiveHours ? letter : letter + pick("주", "w") }
    static func window(_ window: UsageMeter.Window) -> String { window == .fiveHours ? pick("5시간", "5h") : pick("주간", "week") }
    static func automationCount(_ count: Int, running: Int) -> String {
        let total = pick("자동화 \(count)개", count == 1 ? "1 automation" : "\(count) automations")
        return running > 0 ? total + pick(" · \(running)개 백그라운드 실행 중", " · \(running) running in the background") : total
    }
    static func longTermCount(_ count: Int) -> String { pick("장기 세션 \(count)개", count == 1 ? "1 long-term session" : "\(count) long-term sessions") }
    static func todoCount(_ count: Int) -> String { pick("할 일 \(count)개", count == 1 ? "1 todo" : "\(count) todos") }
    static func slotNumber(_ number: Int) -> String { pick("\(number)번 칸", "Slot \(number)") }
    static func days(_ count: Int) -> String { pick("\(count + 1)일째", "Day \(count + 1)") }
    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds)
        return total < 60 ? pick("\(total)초", "\(total)s") : pick("\(total / 60)분 \(total % 60)초", "\(total / 60)m \(total % 60)s")
    }

    static func shortcutMoved(from title: String) -> String { pick("'\(title)'에서 쓰던 단축키를 옮겼습니다.", "Moved the shortcut from '\(title)'.") }

    static func elapsed(since date: Date, now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return pick("방금", "just now") }
        return minutes < 60 ? pick("\(minutes)분", "\(minutes)m") : pick("\(minutes / 60)시간", "\(minutes / 60)h")
    }
}
