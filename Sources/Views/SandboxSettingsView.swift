// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

/// App Group 选择与沙盒授权诊断。全部使用原生 Form，不引入自定义卡片。
struct SandboxSettingsView: View {
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss
    @State private var customGroup = ""
    @State private var diagnostics: String?
    @State private var isRunning = false
    @State private var copied = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Status", value: store.sandboxStatusText)
                LabeledContent("App Group", value: store.appGroupName)
                LabeledContent("Exploit", value: store.escaperMethodTitle)
                LabeledContent("WeChat Container") {
                    Text(store.containerPath.map { ($0 as NSString).lastPathComponent } ?? String(localized: "Not Found"))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } header: {
                Text("Current")
            }

            Section {
                Picker("Exploit", selection: Binding(
                    get: { store.escaperMethod },
                    set: { store.applyEscaperMethod($0) }
                )) {
                    Text("hotd0g").tag(Int(WCEscaperMethod.hotd0g.rawValue))
                    Text("worse_query").tag(Int(WCEscaperMethod.worseQuery.rawValue))
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Exploit")
            } footer: {
                Text("hotd0g needs no App Group and reaches the WeChat container and Media; it is the default. worse_query goes through an App Group container query and is fixed from iOS 27.3 beta 2. The other one is still tried as a fallback.")
            }

            Section {
                ForEach(store.appGroupCandidates, id: \.self) { group in
                    Button {
                        customGroup = group
                        store.applyAppGroup(group)
                    } label: {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group)
                                    .foregroundStyle(Color(uiColor: .label))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(containerExists(group) ? String(localized: "Container available") : String(localized: "No container"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if group == store.appGroupName {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Candidates")
            } footer: {
                Text("In order: set manually, worked this session, from the signature. Tap one to switch and check again.")
            }

            Section {
                TextField("group.com.example", text: $customGroup)
                    .font(.callout.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                Button("Apply and Check Again") {
                    store.applyAppGroup(customGroup.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                .disabled(customGroup.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Clear Manual Group", role: .destructive) {
                    customGroup = ""
                    store.applyAppGroup(nil)
                }
                .disabled(store.appGroupOverride == nil)
            } header: {
                Text("Set Manually")
            } footer: {
                Text("If your signing tool rewrites or adds the group, enter the group that is actually in effect in the certificate.")
            }

            Section {
                Button(isRunning ? String(localized: "Running Self-Check…") : String(localized: "Run Sandbox Self-Check")) { runDiagnostics() }
                    .disabled(isRunning)
                if let diagnostics {
                    NavigationLink("View Diagnostics") {
                        DiagnosticsTextView(text: diagnostics)
                    }
                    Button(copied ? String(localized: "Copied") : String(localized: "Copy Diagnostics")) {
                        UIPasteboard.general.string = diagnostics
                        copied = true
                        Task {
                            try? await Task.sleep(nanoseconds: 1_200_000_000)
                            copied = false
                        }
                    }
                }
            } header: {
                Text("Diagnostics")
            } footer: {
                Text("The self-check requests an extension for a system folder and for the WeChat container, and lists the result for each group and flag.")
            }
        }
        .navigationTitle("Sandbox")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .onAppear {
            customGroup = store.appGroupOverride ?? ""
            store.refreshAppGroupCandidates()
        }
    }

    private func containerExists(_ group: String) -> Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
    }

    private func runDiagnostics() {
        isRunning = true
        Task.detached(priority: .userInitiated) {
            let text = WCAppGroupDiagnostics()
            await MainActor.run {
                diagnostics = text
                isRunning = false
            }
        }
    }
}

struct DiagnosticsTextView: View {
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    UIPasteboard.general.string = text
                } label: {
                    Image(systemName: "doc.on.doc")
                }
            }
        }
    }
}

/// 沙盒 Token 页，版式与功能移植自 HDManager（hseons/HDManager，GPL-3.0）
/// 的 WQMActivationViewController：激活助手发行、剪贴板导入、清除、已激活路径。
struct SandboxTokenView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var paths: [String] = WCActiveSandboxTokenPaths()
    @State private var statusMessage: String?
    @State private var isIssuing = false
    @State private var showsClearConfirmation = false

    var body: some View {
        List {
            Section {
                Button {
                    issueAndImport()
                } label: {
                    Label(isIssuing ? String(localized: "Generating Tokens…") : String(localized: "Auto Generate and Import"),
                          systemImage: "bolt.horizontal.circle")
                }
                .disabled(isIssuing)
                Button {
                    issueAndCopy()
                } label: {
                    Label(isIssuing ? String(localized: "Generating Tokens…") : String(localized: "Generate and Copy Tokens"),
                          systemImage: "key.horizontal")
                }
                .disabled(isIssuing)
            } header: {
                Text("Activation Helper")
            } footer: {
                Text("Issues read-write tokens for the app containers, Media and Library roots and copies them to the clipboard, so another app can import them and run with any Bundle ID. Requires this copy of WCLab to reach hotd0g (exact profile App ID).")
            }

            Section {
                Button {
                    importFromClipboard()
                } label: {
                    Label("Import from Clipboard", systemImage: "doc.on.clipboard")
                }
                Button(role: .destructive) {
                    showsClearConfirmation = true
                } label: {
                    Label("Clear Imported Tokens", systemImage: "trash")
                }
                .disabled(paths.isEmpty)
            } header: {
                Text("Import Token")
            } footer: {
                Text("Supports importing multiple tokens at once, one per line. Paste tokens generated by HDManager, Facet or YangJiiii/blobswap so WCLab can run with any Bundle ID without needing the exact profile App ID.")
            }

            if !paths.isEmpty {
                Section("Active Token Paths") {
                    ForEach(paths, id: \.self) { path in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(path)
                                .font(.caption.monospaced())
                            Text("Read-write")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Related Projects") {
                Link(destination: URL(string: "https://github.com/YangJiiii/blobswap")!) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("blobswap")
                                .foregroundStyle(Color(uiColor: .label))
                            Text("YangJiiii")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                Link(destination: URL(string: "https://github.com/hseons/HDManager")!) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("HDManager")
                                .foregroundStyle(Color(uiColor: .label))
                            Text("hseons")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .navigationTitle("Sandbox Token")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { paths = WCActiveSandboxTokenPaths() }
        .confirmationDialog("Clear imported tokens?", isPresented: $showsClearConfirmation, titleVisibility: .visible) {
            Button("Clear Imported Tokens", role: .destructive) {
                WCClearSandboxTokens()
                paths = []
                statusMessage = String(localized: "Imported tokens cleared.")
                store.bootstrapEnvironment(showError: false)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This immediately revokes the sandbox extensions in this process and deletes the saved tokens.")
        }
        .alert("WCLab", isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button("OK") { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private func issueAndCopy() {
        isIssuing = true
        Task.detached(priority: .userInitiated) {
            let result = WCIssueActivationTokens()
            let text = result["text"] as? String ?? ""
            let failed = result["failed"] as? [String] ?? []
            let issuedCount = (result["tokens"] as? [String])?.count ?? 0
            await MainActor.run {
                isIssuing = false
                if issuedCount > 0 {
                    UIPasteboard.general.string = text
                    statusMessage = failed.isEmpty
                        ? String(localized: "Tokens generated and copied to the clipboard.")
                        : String(localized: "Some tokens could not be generated. The rest were copied to the clipboard.")
                } else {
                    statusMessage = String(localized: "Could not generate tokens. This copy of WCLab may not be able to reach hotd0g.") + (failed.isEmpty ? "" : "\n\n" + failed.joined(separator: "\n"))
                }
            }
        }
    }

    /// 一键：生成 Token 后直接导入本 App 并激活，省去复制/粘贴往返。
    /// 同时把 Token 留在剪贴板，方便再导入其它 App。
    private func issueAndImport() {
        isIssuing = true
        Task.detached(priority: .userInitiated) {
            let result = WCIssueActivationTokens()
            let text = result["text"] as? String ?? ""
            let failed = result["failed"] as? [String] ?? []
            let issuedCount = (result["tokens"] as? [String])?.count ?? 0
            let consumed = issuedCount > 0 ? WCImportSandboxTokens(text, nil) : 0
            await MainActor.run {
                isIssuing = false
                if consumed > 0 {
                    UIPasteboard.general.string = text
                    paths = WCActiveSandboxTokenPaths()
                    store.bootstrapEnvironment(showError: false)
                    statusMessage = failed.isEmpty
                        ? String(localized: "Tokens generated, imported and activated.")
                        : String(localized: "Some tokens could not be generated. The rest were imported and activated.")
                } else if issuedCount > 0 {
                    UIPasteboard.general.string = text
                    statusMessage = String(localized: "Tokens generated and copied, but importing them failed.")
                } else {
                    statusMessage = String(localized: "Could not generate tokens. This copy of WCLab may not be able to reach hotd0g.") + (failed.isEmpty ? "" : "\n\n" + failed.joined(separator: "\n"))
                }
            }
        }
    }

    private func importFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            statusMessage = String(localized: "Clipboard is empty.")
            return
        }
        let consumed = WCImportSandboxTokens(raw, nil)
        paths = WCActiveSandboxTokenPaths()
        if consumed > 0 {
            statusMessage = String(localized: "Token imported and activated.")
            store.bootstrapEnvironment(showError: false)
        } else {
            statusMessage = String(localized: "Invalid or expired sandbox token.")
        }
    }
}
