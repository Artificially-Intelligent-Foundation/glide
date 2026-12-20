import AppKit
import GlideCore
import GlideTransport

public final class SettingsView: NSView {
    private let store: SettingsStore

    private let llmBase = Views.fieldBox(font: Typography.body(12))
    private let llmKey = Views.fieldBox(font: Typography.body(12), secure: true)
    private let llmModel = Views.fieldBox(font: Typography.body(12))
    private let llmContext = Views.fieldBox(font: Typography.body(12))
    private let llmReasoning = NSPopUpButton()
    private let jevBase = Views.fieldBox(font: Typography.body(12))
    private let jevKey = Views.fieldBox(font: Typography.body(12), secure: true)
    private let jevModel = Views.fieldBox(font: Typography.body(12))
    private let jevImages = NSSwitch()
    private let jevBoxes = NSSwitch()
    private let jevWheel = NSSwitch()
    private let badges = NSSwitch()
    private let fileLog = NSSwitch()
    private let llmResult = Views.label("", font: Typography.body(11), color: Theme.secondary)
    private let jevResult = Views.label("", font: Typography.body(11), color: Theme.secondary)
    private lazy var llmTest = SmallButton(title: "Test") { [weak self] in self?.runLLMTest() }
    private lazy var jevTest = SmallButton(title: "Test") { [weak self] in self?.runJevTest() }

    public init(store: SettingsStore) {
        self.store = store
        super.init(frame: NSRect(x: 0, y: 0, width: 460, height: 800))
        wantsLayer = true
        layer?.backgroundColor = Theme.background.cgColor
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 460),
            heightAnchor.constraint(equalToConstant: 800),
        ])
        build()
        load()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func build() {
        for box in [llmBase, llmKey, llmModel, llmContext, jevBase, jevKey, jevModel] {
            box.field.target = self
            box.field.action = #selector(commit)
            box.field.cell?.sendsActionOnEndEditing = true
        }
        llmReasoning.addItems(withTitles: ["off", "low", "medium", "high"])
        llmReasoning.target = self
        llmReasoning.action = #selector(commit)
        llmReasoning.appearance = NSAppearance(named: .darkAqua)

        badges.target = self
        badges.action = #selector(commit)

        for toggle in [jevImages, jevBoxes, jevWheel, fileLog] {
            toggle.target = self
            toggle.action = #selector(commit)
        }

        let stack = NSStackView(views: [
            SettingsRow.sectionTitle("LLM"),
            SettingsRow.labeled("Endpoint", control: llmBase),
            SettingsRow.labeled("API key", control: llmKey),
            SettingsRow.labeled("Model", control: llmModel),
            SettingsRow.labeled("Max context", control: llmContext),
            SettingsRow.labeled("Reasoning", control: llmReasoning),
            SettingsRow.labeled("Connection", control: testRow(llmTest, llmResult)),
            Views.label("OpenAI-compatible API.", font: Typography.body(11), color: Theme.secondary),
            spacer(6),
            SettingsRow.sectionTitle("Jev"),
            SettingsRow.labeled("Endpoint", control: jevBase),
            SettingsRow.labeled("API key", control: jevKey),
            SettingsRow.labeled("Model", control: jevModel),
            SettingsRow.labeled("Screenshots", control: jevImages),
            SettingsRow.labeled("Boxes", control: jevBoxes),
            SettingsRow.labeled("Wheel scrolling", control: jevWheel),
            SettingsRow.labeled("Connection", control: testRow(jevTest, jevResult)),
            spacer(6),
            SettingsRow.sectionTitle("General"),
            SettingsRow.labeled("Element badges", control: badges),
            SettingsRow.labeled("Log to file", control: fileLog),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 24),
            llmBase.widthAnchor.constraint(greaterThanOrEqualToConstant: 280),
        ])
    }

    private func testRow(_ button: NSButton, _ label: NSTextField) -> NSView {
        label.lineBreakMode = .byTruncatingTail
        let stack = NSStackView(views: [button, label])
        stack.orientation = .horizontal
        stack.spacing = 10
        stack.alignment = .centerY
        return stack
    }

    private func setResult(_ label: NSTextField, ok: Bool, text: String) {
        label.stringValue = text
        label.textColor = ok ? NSColor(white: 0.72, alpha: 1) : NSColor.systemRed
    }

    private func runLLMTest() {
        llmTest.setBusy(true)
        setResult(llmResult, ok: true, text: "Testing…")
        let settings = store.settings.llm
        Task { @MainActor in
            let result = await EndpointProbe.testLLM(settings)
            self.llmTest.setBusy(false)
            self.setResult(self.llmResult, ok: result.ok, text: result.message)
        }
    }

    private func runJevTest() {
        jevTest.setBusy(true)
        setResult(jevResult, ok: true, text: "Testing…")
        let settings = store.settings.jev
        Task { @MainActor in
            let result = await EndpointProbe.testJev(settings)
            self.jevTest.setBusy(false)
            self.setResult(self.jevResult, ok: result.ok, text: result.message)
            guard result.ok, let images = result.supportsImages else { return }
            self.store.settings.jev.imageDialect = result.dialect ?? self.store.settings.jev.imageDialect
            self.store.settings.jev.sendsImages = images
            self.store.settings.jev.supportsBoxes = result.supportsBoxes ?? false
            self.store.persist()
            self.jevImages.state = images ? .on : .off
            self.jevBoxes.state = (result.supportsBoxes ?? false) ? .on : .off
            self.jevBoxes.isEnabled = images
        }
    }

    private func spacer(_ height: CGFloat) -> NSView {
        let view = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        return view
    }

    private func load() {
        llmBase.text = store.settings.llm.baseURL
        llmKey.text = store.settings.llm.apiKey
        llmModel.text = store.settings.llm.model
        llmContext.text = String(store.settings.llm.maxContextTokens)
        llmReasoning.selectItem(withTitle: store.settings.llm.reasoning)
        jevBase.text = store.settings.jev.baseURL
        jevKey.text = store.settings.jev.apiKey
        jevModel.text = store.settings.jev.model
        badges.state = store.settings.showBadges ? .on : .off
        fileLog.state = store.settings.fileLogging ? .on : .off
        jevImages.state = store.settings.jev.sendsImages ? .on : .off
        jevBoxes.state = store.settings.jev.supportsBoxes ? .on : .off
        jevWheel.state = store.settings.jev.usesWheel ? .on : .off
        jevBoxes.isEnabled = store.settings.jev.sendsImages
    }

    @objc private func commit() {
        store.settings.llm.baseURL = llmBase.text
        store.settings.llm.apiKey = llmKey.text
        store.settings.llm.model = llmModel.text
        store.settings.llm.maxContextTokens = Int(llmContext.text) ?? 64_000
        store.settings.llm.reasoning = llmReasoning.titleOfSelectedItem ?? "medium"
        store.settings.jev.baseURL = jevBase.text
        store.settings.jev.apiKey = jevKey.text
        store.settings.jev.model = jevModel.text
        store.settings.jev.sendsImages = jevImages.state == .on
        store.settings.jev.supportsBoxes = jevBoxes.state == .on
        store.settings.jev.usesWheel = jevWheel.state == .on
        store.settings.showBadges = badges.state == .on
        store.settings.fileLogging = fileLog.state == .on
        FileLog.shared.isEnabled = store.settings.fileLogging
        jevBoxes.isEnabled = jevImages.state == .on
        if jevImages.state == .off { jevBoxes.state = .off }
        store.persist()
    }
}
