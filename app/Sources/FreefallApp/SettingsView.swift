import FreefallClient
import FreefallCore
import SwiftUI

/// Settings: 700 x 520, sidebar + grouped forms.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "General", voice = "Voice", models = "Models", safety = "Safety", shortcuts = "Shortcuts", privacy = "Privacy", about = "About"
        var id: String { rawValue }
        var title: String { L10n.tr(rawValue) }
        var icon: (String, Color) {
            switch self {
            case .general: return ("gearshape.fill", .gray)
            case .voice: return ("mic.fill", P.canopy)
            case .models: return ("cpu", P.sky)
            case .safety: return ("shield.fill", P.hold)
            case .shortcuts: return ("command", .gray)
            case .privacy: return ("lock.fill", P.landed)
            case .about: return ("info", .gray)
            }
        }
    }

    @ObservedObject var state: AppState
    @State var pane: Pane? = .general
    @StateObject var mic = MicrophonePermission()

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { p in
                Label {
                    Text(p.title).font(T.body)
                } icon: {
                    Image(systemName: p.icon.0).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(RoundedRectangle(cornerRadius: 5).fill(p.icon.1.opacity(0.85)))
                }
                .tag(p)
            }
            .navigationSplitViewColumnWidth(170)
        } detail: {
            Group {
                switch pane ?? .general {
                case .general: general
                case .models: models
                case .safety: safety
                case .privacy: privacy
                case .shortcuts: shortcuts
                case .voice: voice
                case .about: about
                }
            }
            .formStyle(.grouped)
            .toggleStyle(CanopySwitch())
            .safeAreaInset(edge: .top, spacing: 0) {
                Text((pane ?? .general).title).font(T.title).foregroundStyle(P.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.top, 14)
            }
        }
        .tint(P.canopy)
        .frame(width: 700, height: 520)
    }

    var general: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Behaviour"))) {
                LabeledContent(L10n.tr("Input mode")) {
                    ModeSegments(mode: $state.mode, driveAllowed: state.driveConsent).frame(width: 320)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(L10n.tr("Speed"))
                        Spacer()
                        Text(L10n.tr("Careful")).font(T.caption).foregroundStyle(P.ink3)
                        Slider(value: $state.speed, in: 0...1, step: 0.5).frame(width: 150)
                        Text(L10n.tr("Fast")).font(T.caption).foregroundStyle(P.ink3)
                    }
                    Text(L10n.tr("Careful waits for the screen to settle after every step.")).font(T.callout).foregroundStyle(P.ink2)
                }
                Toggle(L10n.tr("Show the buddy"), isOn: $state.showBuddy)
                Toggle(L10n.tr("Follow my cursor when idle"), isOn: $state.followCursor)
            }
            safetySection
            brainSection
        }
    }

    var safetySection: some View {
        Section(header: FormHeader(L10n.tr("Safety"))) {
            Toggle(isOn: $state.confirmRisky) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Ask before sending, deleting, paying or entering a password"))
                    Text(L10n.tr("Everything else runs without asking. Off: Freefall never asks.")).font(T.callout).foregroundStyle(P.ink2)
                }
            }
            Stepper(value: $state.countdown, in: 1...10) {
                HStack { Text(L10n.tr("Countdown")); Spacer(); Text(L10n.format("%d s", state.countdown)).font(T.mono.monospacedDigit()).foregroundStyle(P.ink2) }
            }
            Toggle(isOn: $state.driveConsent) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Allow Drive mode"))
                    Text(L10n.tr("Drive uses your real mouse and keyboard. Press Esc twice to stop.")).font(T.callout).foregroundStyle(P.ink2)
                }
            }
            LabeledContent(L10n.tr("Stop")) { Text(L10n.tr("Esc twice, always on")).foregroundStyle(P.ink2) }
            VStack(alignment: .leading, spacing: 4) {
                Picker(L10n.tr("Pointer tolerance"), selection: $state.pointerTolerance) {
                    ForEach(PointerTolerance.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(state.pointerTolerance.note + " " + L10n.tr("Used in Drive and Dry-run.")).font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }

    var brainSection: some View {
        Section(header: FormHeader(L10n.tr("Brain"))) {
            LabeledContent(L10n.tr("Brain")) {
                HStack(spacing: 8) {
                    statusDot
                    TextField("", text: $state.brainURL).font(T.mono).textFieldStyle(.roundedBorder).frame(width: 230)
                    if case .unreachable = state.status { Button(L10n.tr("Retry")) { state.connect() } }
                }
            }
            if let note = state.brainNote {
                Text(note).font(T.callout).foregroundStyle(P.ink2).textSelection(.enabled)
            }
            Toggle(isOn: $state.autoStartBrain) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Start the brain automatically"))
                    Text(L10n.tr("When nothing answers at a local brain URL, Freefall starts one with your model and keys."))
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            LabeledContent(L10n.tr("Provider and model")) {
                HStack {
                    Picker("", selection: Binding(get: { state.provider }, set: { name in
                        state.provider = name
                        state.model = BrainLaunch.provider(named: name).defaultModel
                        state.brainSettingsChanged()
                    })) {
                        ForEach(BrainLaunch.providers, id: \.name) { Text(L10n.tr($0.name)).tag($0.name) }
                    }.labelsHidden().frame(width: 110)
                    TextField("", text: $state.model).font(T.mono).textFieldStyle(.roundedBorder).frame(width: 130)
                        .onSubmit { state.brainSettingsChanged() }
                }
            }
            ChatGPTPlanRow(state: state)
        }
    }

    var statusDot: some View {
        let (text, color): (String, Color) = {
            switch state.status {
            case .connected: return (L10n.tr("Connected"), P.landed)
            case .connecting: return (L10n.tr("Connecting"), P.hold)
            case .unreachable: return (L10n.tr("Not reachable"), P.cutaway)
            case .off: return (L10n.tr("Not connected"), P.ink3)
            }
        }()
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(T.caption).foregroundStyle(P.ink2)
        }
    }

    @State var keyDraft = KeychainDraft()
    @State var keyAccount = "OPENAI_API_KEY"

    var models: some View {
        Form {
            brainSection
            Section(header: FormHeader(L10n.tr("API keys"))) {
                Picker(L10n.tr("Key"), selection: $keyAccount) {
                    ForEach(BrainLaunch.keyAccounts, id: \.self) { Text($0).font(T.mono) }
                }
                .onChange(of: keyAccount) { _, _ in
                    keyDraft = KeychainDraft()
                }
                if KeychainStore.has(account: keyAccount) && !keyDraft.replacing {
                    LabeledContent(L10n.tr("Saved in Keychain")) {
                        Button(L10n.tr("Replace")) { keyDraft.beginReplacement() }
                    }
                } else {
                    HStack {
                        SecureField(L10n.tr("Paste the key"), text: $keyDraft.value)
                        Button(L10n.tr("Save")) {
                            if keyDraft.save(using: { KeychainStore.save($0, account: keyAccount) }) {
                                state.brainSettingsChanged()
                            }
                        }.disabled(!keyDraft.canSave)
                    }
                }
                if keyDraft.saveFailed { Text(L10n.tr("Could not save to Keychain. Try again.")).foregroundStyle(.red) }
                Text(L10n.tr("Keys stay in your login Keychain. Freefall hands the selected model's key (and the OpenAI key, for voice) only to the brain it starts on this Mac, as that process's environment: never over the network, never to files or logs. Saving a key or changing the model restarts that brain. A brain you start yourself, or a remote one, uses its own environment."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }

    var safety: some View { Form { safetySection } }

    var privacy: some View {
        Form {
            Section(header: FormHeader(L10n.tr("What leaves your Mac"))) {
                Picker(L10n.tr("Share"), selection: $state.captureMode) {
                    Text(L10n.tr("Whole screen")).tag(CaptureMode.screen)
                    Text(L10n.tr("Private mode: one app")).tag(CaptureMode.app)
                }
                if state.captureMode == .app {
                    Picker(L10n.tr("App to share"), selection: $state.privateApp) {
                        Text(L10n.tr("Pick an app")).tag("")
                        ForEach(Self.appChoices(state.privateApp), id: \.self) { Text($0).tag($0) }
                    }
                }
                Text(state.sendingText + ".").font(T.callout).foregroundStyle(P.ink2)
                Text(state.captureMode == .screen
                     ? L10n.tr("Every window on the display you are using streams to the model while Freefall runs, plus your voice and the text of the app you are using.")
                     : L10n.tr("Only that app's windows are sent; everything else is blacked out, and Freefall reads and acts in that app only."))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
            Section(header: FormHeader(L10n.tr("What the model sees"))) {
                Toggle(L10n.tr("Let the model see Freefall"), isOn: $state.letModelSeeFreefall)
                Text(L10n.tr("Off: the buddy, pills and popover are hidden from screen capture.")).font(T.callout).foregroundStyle(P.ink2)
            }
            Section(header: FormHeader(L10n.tr("Permissions"))) {
                permissionRow("Screen Recording", CGPreflightScreenCaptureAccess()) {
                    PermissionsModel.open("Privacy_ScreenCapture")
                }
                permissionRow("Accessibility", AXIsProcessTrusted()) {
                    PermissionsModel.open("Privacy_Accessibility")
                }
                permissionRow("Microphone", mic.status == .authorized,
                              button: mic.status == .notDetermined ? "Allow" : "Open") {
                    Task { await mic.resolve { PermissionsModel.open("Privacy_Microphone") } }
                }
                .disabled(mic.requesting)
                .onAppear { mic.refresh() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    mic.refresh()
                }
            }
        }
    }

    /// Running apps for the Private mode picker, keeping the saved one listed.
    static func appChoices(_ saved: String) -> [String] {
        var apps = AppState.shareableApps()
        if !saved.isEmpty, !apps.contains(saved) { apps.insert(saved, at: 0) }
        return apps
    }

    func permissionRow(_ name: String, _ ok: Bool, button: String = "Open", action: @escaping () -> Void) -> some View {
        LabeledContent(L10n.tr(name)) {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle").foregroundStyle(ok ? P.landed : P.ink3)
                Button(L10n.tr(button), action: action)
            }
        }
    }

    var shortcuts: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Keys"))) {
                LabeledContent(L10n.tr("Push to talk")) { Keycap(text: Freefall.talkShortcut) }
                LabeledContent(L10n.tr("Stop everything")) { Keycap(text: L10n.tr("Esc Esc")) }
                LabeledContent(L10n.tr("Confirm / cancel")) { HStack { Keycap(text: L10n.tr("Return")); Keycap(text: L10n.tr("Esc")) } }
            }
        }
    }

    var voice: some View {
        Form {
            Section(header: FormHeader(L10n.tr("Voice"))) {
                LabeledContent(L10n.tr("Microphone")) { Text(L10n.tr("System default")).foregroundStyle(P.ink2) }
                LabeledContent(L10n.tr("Format")) { Text(L10n.tr("24 kHz mono, 40 ms chunks")).font(T.mono).foregroundStyle(P.ink2) }
                Text(L10n.tr("The microphone opens while you hold the talk keys, and stays open while Live is on.")).font(T.callout).foregroundStyle(P.ink2)
            }
            Section(header: FormHeader(L10n.tr("Spoken replies"))) {
                Toggle(L10n.tr("Speak replies"), isOn: $state.voiceOn)
                Picker(L10n.tr("Voice engine"), selection: $state.voiceEngine) {
                    Text(L10n.tr("On this Mac")).tag(SpeechSettings.Engine.system)
                    Text(L10n.tr("OpenAI (cloud)")).tag(SpeechSettings.Engine.openai)
                }
                .disabled(!state.voiceOn)
                .onChange(of: state.voiceEngine) { _, _ in state.voiceName = "" }
                Picker(L10n.tr("Voice"), selection: $state.voiceName) {
                    Text(L10n.tr("Default")).tag("")
                    if state.voiceEngine == .system {
                        ForEach(SystemSpeech.voices, id: \.id) { v in Text(v.name).tag(v.id) }
                    } else {
                        ForEach(SpeechSettings.cloudVoices, id: \.self) { Text($0.capitalized).tag($0) }
                    }
                }
                .disabled(!state.voiceOn)
                HStack {
                    Text(L10n.tr("Rate"))
                    Spacer()
                    Text(L10n.tr("Slow")).font(T.caption).foregroundStyle(P.ink3)
                    Slider(value: $state.voiceRate, in: 0...1).frame(width: 150)
                    Text(L10n.tr("Fast")).font(T.caption).foregroundStyle(P.ink3)
                }
                .disabled(!state.voiceOn)
                Text(state.voiceEngine == .system
                     ? L10n.tr("Spoken on this Mac: no key, nothing leaves your computer. The talk keys or Esc stop it at once.")
                     : (KeychainStore.has(account: "OPENAI_API_KEY")
                        ? L10n.tr("Each reply's text goes to OpenAI with your OpenAI key and plays as it streams. The talk keys or Esc stop it at once.")
                        : L10n.tr("Needs an OpenAI key (Settings > Models). Until then replies are spoken on this Mac.")))
                    .font(T.callout).foregroundStyle(P.ink2)
            }
        }
    }

    var about: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    DropMark(size: 36)
                    VStack(alignment: .leading) {
                        Text("Freefall").font(T.title)
                        Text(L10n.format("Version %@. Open source, model-agnostic.", Freefall.version)).font(T.callout).foregroundStyle(P.ink2)
                    }
                }
            }
        }
    }
}
