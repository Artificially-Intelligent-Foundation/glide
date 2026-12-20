import AppKit
import GlideCore

final class ModelsSlideView: NSView {
    var onContinue: (() -> Void)?

    private let title = Views.label("Models", font: Typography.display(30))
    private let llmBase = Views.fieldBox(font: Typography.body(12))
    private let llmKey = Views.fieldBox(font: Typography.body(12), secure: true)
    private let llmModel = Views.fieldBox(font: Typography.body(12))
    private let jevBase = Views.fieldBox(font: Typography.body(12))
    private let jevKey = Views.fieldBox(font: Typography.body(12), secure: true)
    private let jevModel = Views.fieldBox(font: Typography.body(12))
    private lazy var button = FilledButton(title: "Continue", target: self,
                                           action: #selector(continueTapped))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        let stack = NSStackView(views: [
            SettingsRow.sectionTitle("LLM"),
            SettingsRow.labeled("Endpoint", control: llmBase),
            SettingsRow.labeled("API key", control: llmKey),
            SettingsRow.labeled("Model", control: llmModel),
            Views.label("OpenAI-compatible API.", font: Typography.body(11), color: Theme.secondary),
            gap(10),
            SettingsRow.sectionTitle("Jev"),
            SettingsRow.labeled("Endpoint", control: jevBase),
            SettingsRow.labeled("API key", control: jevKey),
            SettingsRow.labeled("Model", control: jevModel),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(title)
        addSubview(stack)
        addSubview(button)

        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 38),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 42),

            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 38),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -38),
            stack.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 20),

            llmBase.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
            jevBase.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),

            button.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -38),
            button.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -38),
            button.widthAnchor.constraint(equalToConstant: 132),
            button.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func gap(_ height: CGFloat) -> NSView {
        let view = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        return view
    }

    @objc private func continueTapped() { onContinue?() }

    func load(from store: SettingsStore) {
        llmBase.text = store.settings.llm.baseURL
        llmKey.text = store.settings.llm.apiKey
        llmModel.text = store.settings.llm.model
        jevBase.text = store.settings.jev.baseURL
        jevKey.text = store.settings.jev.apiKey
        jevModel.text = store.settings.jev.model
    }

    func apply(to store: SettingsStore, baseURL: (String, String), key: (String, String)) {
        store.update { settings in
            settings.llm.baseURL = baseURL.0
            settings.llm.apiKey = key.0
            settings.llm.model = llmModel.text
            settings.jev.baseURL = baseURL.1
            settings.jev.apiKey = key.1
            settings.jev.model = jevModel.text
        }
    }

    var values: (llmBase: String, llmKey: String, llmModel: String,
                 jevBase: String, jevKey: String, jevModel: String) {
        (llmBase.text, llmKey.text, llmModel.text,
         jevBase.text, jevKey.text, jevModel.text)
    }
}
