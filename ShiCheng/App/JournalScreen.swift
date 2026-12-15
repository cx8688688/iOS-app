import SwiftUI

struct JournalScreen: View {
    @Environment(TravelStore.self) private var store
    @Environment(CityRouter.self) private var router
    @State private var editing: Stop?
    @State private var undoing: Stop?

    var body: some View {
        let journey = store.journey
        let stops = journey.visited(in: store.trail)
        Screen {
            if stops.isEmpty {
                ContentUnavailableView {
                    Label("手记还是空的", systemImage: "book.closed")
                } description: {
                    Text("每次到访后按一下打卡，就能在这里写下自己的见闻。")
                } actions: {
                    Button("去漫游") { router.show(.walk) }
                        .buttonStyle(SunButtonStyle())
                }
                .padding(.top, 45)
            } else {
                ForEach(stops) { stop in
                    if let visit = journey.visits[stop.id] {
                        VStack(alignment: .leading, spacing: 12) {
                            Photo(journey.taste(at: stop)?.image ?? stop.site.image)
                                .aspectRatio(2.05, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            Text(stop.site.name).font(.title3.bold())
                            Text(visit.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(journey.memory(at: stop))
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                                .lineSpacing(4)
                            if !visit.note.isEmpty {
                                Text(visit.note)
                                    .lineSpacing(4)
                                    .textSelection(.enabled)
                                    .accessibilityIdentifier("journal.note." + stop.id)
                            }
                            Divider()
                            HStack {
                                Button {
                                    editing = stop
                                } label: {
                                    Label(visit.note.isEmpty ? "写手记" : "编辑手记", systemImage: "square.and.pencil")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(minHeight: 44)
                                }
                                .accessibilityIdentifier("journal.edit." + stop.id)
                                Spacer()
                                Button("撤销打卡") { undoing = stop }
                                    .foregroundStyle(.secondary)
                                    .font(.subheadline)
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("journal.undo." + stop.id)
                            }
                        }
                        .padding(.horizontal, 17)
                        .padding(.top, 17)
                        .padding(.bottom, 6)
                        .paperCard()
                    }
                }
            }
        }
        .navigationTitle("漫游手记")
        .sheet(item: $editing) { stop in
            NoteEditor(stop: stop, initial: journey.visits[stop.id]?.note ?? "")
        }
        .confirmationDialog("确认撤销这次打卡？",
                            isPresented: Binding(get: { undoing != nil }, set: { if !$0 { undoing = nil } }),
                            titleVisibility: .visible, presenting: undoing) { stop in
            Button("撤销\(stop.shortName)打卡", role: .destructive) {
                store.change { journey, _ in journey.undoCheckIn(stop.id) }
            }
            Button("保留", role: .cancel) {}
        } message: { _ in
            Text("这次打卡时间和手记将一并移除，徽章按剩余站点重新计算。收藏与小吃选择会保留。")
        }
    }
}

private struct NoteEditor: View {
    let stop: Stop
    let initial: String
    @State private var text: String
    @State private var discard = false
    @State private var remove = false
    @State private var errorMessage: String?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(TravelStore.self) private var store

    init(stop: Stop, initial: String) {
        self.stop = stop
        self.initial = initial
        _text = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 13) {
                Text("今天，\(stop.shortName)有什么让你停下脚步？")
                    .font(.headline)
                TextEditor(text: $text)
                    .focused($focused)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .paperCard(18)
                    .accessibilityLabel("手记正文")
                    .accessibilityIdentifier("note.body")
                HStack {
                    Text(store.storage == .temporary ? "临时浏览，退出后不保留" : "只留在本机，不放进纪念票")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(text.count) / \(Visit.noteLimit)")
                        .monospacedDigit()
                        .foregroundStyle(text.count > Visit.noteLimit ? Color.red : .secondary)
                }
                .font(.footnote)
                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(18)
            .background(Color.canvas)
            .navigationTitle("写手记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if text == initial { dismiss() } else { discard = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if !initial.isEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            remove = true
                        } else {
                            save()
                        }
                    }
                    .disabled(text.count > Visit.noteLimit)
                    .accessibilityIdentifier("note.save")
                }
            }
        }
        .interactiveDismissDisabled(text != initial)
        .onAppear { focused = true }
        .confirmationDialog("放弃本次修改？", isPresented: $discard, titleVisibility: .visible) {
            Button("放弃修改", role: .destructive) { dismiss() }
            Button("继续编辑", role: .cancel) {}
        }
        .confirmationDialog("清空这段手记？", isPresented: $remove, titleVisibility: .visible) {
            Button("清空手记", role: .destructive) { save() }
            Button("继续编辑", role: .cancel) {}
        }
    }

    private func save() {
        do {
            try store.commitNote(text, at: stop.id)
            dismiss()
        } catch PassportFile.Issue.fileChanged {
            errorMessage = "本机护照有变动，未覆盖原件。请先复制这段文字，再重新打开拾城。"
        } catch {
            errorMessage = "还没写入本机，草稿留在此页。请检查存储空间后重试。"
        }
    }
}
