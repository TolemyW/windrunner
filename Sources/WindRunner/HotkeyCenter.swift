import Carbon.HIToolbox
import WindRunnerCore

/// Registers system-wide shortcuts. Only the registered combinations reach WindRunner; other typing does not.
@MainActor
final class HotkeyCenter {
    var onPress: ((_ commandID: String, _ time: TimeInterval) -> Void)?
    private(set) var failedCommandIDs: Set<String> = []

    private var registered: [UInt32: (commandID: String, ref: EventHotKeyRef)] = [:]
    private var handler: EventHandlerRef?
    private static let signature: OSType = 0x574E_4452 // "WNDR"

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let number = id.id, time = GetEventTime(event)
            let center = Unmanaged<HotkeyCenter>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { center.pressed(number, at: time) }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(_ commands: [WindowCommand]) {
        unregisterAll()
        for (index, command) in commands.enumerated() {
            guard let hotkey = command.hotkey else { continue }
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
            let status = RegisterEventHotKey(hotkey.keyCode, hotkey.modifiers.rawValue, id, GetEventDispatcherTarget(), 0, &ref)
            if status == noErr, let ref {
                registered[UInt32(index)] = (command.id, ref)
            } else {
                failedCommandIDs.insert(command.id)
            }
        }
    }

    func unregisterAll() {
        registered.values.forEach { UnregisterEventHotKey($0.ref) }
        registered = [:]
        failedCommandIDs = []
    }

    private func pressed(_ number: UInt32, at time: TimeInterval) {
        guard let entry = registered[number] else { return }
        onPress?(entry.commandID, time)
    }
}

extension Hotkey {
    @MainActor var displayString: String { modifiers.symbols + keyName }

    @MainActor var keyName: String { layoutIndependentKeyName ?? character?.uppercased() ?? "Key \(keyCode)" }

    /// The character this key types on the current keyboard layout.
    @MainActor private var character: String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0, length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes -> OSStatus in
            guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return OSStatus(paramErr) }
            return UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                  OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0 else { return nil }
        let text = String(utf16CodeUnits: characters, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
