import SwiftUI

/// The screen shown instead of the sessions.
struct ModeScreen: View {
    @ObservedObject var app: AppState
    let store: WorkspaceStore
    let automations: AutomationStore
    let todos: TodoStore
    let automationModel: AutomationScreenModel
    let longTermModel: LongTermModel
    let todoModel: TodoBoardModel

    var body: some View {
        switch app.mode {
        case .sessions: Color.theme(\.background)
        case .automations: AutomationScreen(model: automationModel, store: automations)
        case .longTerm: LongTermScreen(model: longTermModel, store: store)
        case .todo: TodoScreen(model: todoModel, todos: todos)
        }
    }
}
