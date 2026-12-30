import AppKit
import Carbon.HIToolbox
import Testing
@testable import TileTok

@Test func commandChordMatchesMenuAndGlobalListeners() {
    #expect(ShortcutModifiers.primary.menu == [.control, .option, .command])
    #expect(ShortcutModifiers.primary.carbon == UInt32(controlKey | optionKey | cmdKey))
    #expect(ShortcutModifiers.matches([.maskControl, .maskAlternate, .maskCommand]))
    #expect(ShortcutModifiers.matches([
        .maskControl, .maskAlternate, .maskCommand, .maskNumericPad, .maskSecondaryFn, .maskAlphaShift
    ]))
}

@Test func originalShiftChordStillWorks() {
    #expect(ShortcutModifiers.original.carbon == UInt32(controlKey | optionKey | shiftKey))
    #expect(ShortcutModifiers.matches([.maskControl, .maskAlternate, .maskShift]))
}

@Test func otherModifierCombinationsPassThrough() {
    #expect(!ShortcutModifiers.matches([.maskControl, .maskAlternate]))
    #expect(!ShortcutModifiers.matches([.maskControl, .maskCommand]))
    #expect(!ShortcutModifiers.matches([.maskAlternate, .maskCommand]))
    #expect(!ShortcutModifiers.matches([.maskControl, .maskAlternate, .maskCommand, .maskShift]))
}

@Test func echoedKeystrokeIsMarkedAndOtherwiseUnchanged() throws {
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_F), keyDown: true))
    event.flags = [.maskControl, .maskAlternate, .maskCommand]
    let copy = try #require(KeystrokeEcho.markedCopy(of: event))

    #expect(KeystrokeEcho.isEcho(copy))
    #expect(!KeystrokeEcho.isEcho(event))
    #expect(copy.type == .keyDown)
    #expect(copy.flags == event.flags)
    #expect(copy.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_F))
}
