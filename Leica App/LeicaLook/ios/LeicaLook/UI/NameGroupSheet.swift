import SwiftUI

/// Chọn nhóm: nhóm có sẵn hoặc tạo nhóm mới.
struct GroupChooser: View {
    @EnvironmentObject var store: FilterStore
    @Binding var group: String
    @State private var choice = ""
    @State private var newName = ""
    private let newTag = "__new__"
    var body: some View {
        Picker("Nhóm", selection: $choice) {
            ForEach(store.allGroups(), id: \.self) { Text(L($0)).tag($0) }
            Text("＋ Nhóm mới…").tag(newTag)
        }
        .onAppear { choice = group; if choice.isEmpty { choice = Groups.mine } }
        .onChange(of: choice) { _, c in if c != newTag { group = c } else { group = newName } }
        if choice == newTag {
            TextField("Tên nhóm mới", text: $newName).onChange(of: newName) { _, n in group = n }
        }
    }
}

/// Hộp đặt tên + chọn nhóm khi lưu filter.
struct NameGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State var name: String
    let note: String?
    @State var group: String
    let onConfirm: (String, String) -> Void
    init(title: String, initialName: String, note: String?, initialGroup: String, onConfirm: @escaping (String, String) -> Void) {
        self.title = title; _name = State(initialValue: initialName); self.note = note; _group = State(initialValue: initialGroup); self.onConfirm = onConfirm
    }
    var body: some View {
        NavigationStack {
            Form {
                if let n = note { Section { Text(n).font(.footnote).foregroundStyle(.secondary) } }
                Section("Tên filter") { TextField("Tên", text: $name) }
                Section { GroupChooser(group: $group) }
            }
            .navigationTitle(L(title)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Huỷ") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Lưu") { onConfirm(name, group); dismiss() }.bold().disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
