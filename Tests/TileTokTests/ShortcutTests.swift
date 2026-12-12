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
