import SwiftUI

/// `Add Rule` (the panel's button; the mock's "not shown"): type `Tool` or `Tool(pattern)`, pick Allow, Ask or Deny, read the
/// line it writes, then write to the file the panel showed, with Undo after. A shape the engine refuses, or a rule already in
/// the file, is said under the field and nothing is written. The primary button is the sheet's one primary (RD11).
struct RulesAddSheet: View {
    let state: RulesPageState
    let draft: RulesAddDraft
    let fileName: String

    var body: some View {
        let text = Binding(get: { state.addDraft?.text ?? "" }, set: { state.setAddText($0) })
        let isEmpty = draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        DialogSheet(title: "Add Rule", note: RulesWriteWording.addPreview(draft.text, as: draft.verdict, to: fileName),
                    isWorking: draft.isChecking, cancel: { state.closeAdd() }) {
            VStack(alignment: .leading, spacing: SpaceRole.step12) {
                TextInputField(placeholder: "Bash(git log:*)", text: text, label: "Rule", isMono: true, message: draft.refusal) {
                    state.submitAdd(fileName: fileName)
                }
                PermissionDial(selection: draft.verdict, label: "Permission") { state.setAddVerdict($0) }
            }
            // What the check and the write send is what the sheet shows: nothing in it changes until they answer.
            .disabled(draft.isChecking)
            .padding(.top, SpaceRole.step8)
        } confirm: {
            Button { state.submitAdd(fileName: fileName) } label: { Text("Add Rule").frame(maxWidth: .infinity) }
                .buttonStyle(PushButtonStyle(.primary, isLoading: draft.isChecking))
                .focusEffectDisabled()
                .disabled(isEmpty)
        }
    }
}
