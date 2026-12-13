import XCTest
@testable import vox

final class AppSettingsTests: XCTestCase {
    func testPinnedAudioInputDeviceUIDPersistsAndCanReturnToSystemDefault() {
        let defaults = UserDefaults.standard
        let key = "audioInputDeviceUID"
        let previous = defaults.object(forKey: key)
        defer {
            if let previous {
                defaults.set(previous, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        defaults.removeObject(forKey: key)
        XCTAssertNil(AppSettings.audioInputDeviceUID)

        AppSettings.audioInputDeviceUID = "AppleUSBAudioEngine:test"
        XCTAssertEqual(AppSettings.audioInputDeviceUID, "AppleUSBAudioEngine:test")

        AppSettings.audioInputDeviceUID = nil
        XCTAssertNil(AppSettings.audioInputDeviceUID)
    }

    func testDictationProviderDefaultsPersistsAndKeepsDirectModelPreference() {
        let defaults = UserDefaults.standard
        let keys = ["dictationProvider", "transcriptionModel"]
        let previous = keys.map { defaults.object(forKey: $0) }
        defer {
            for (key, value) in zip(keys, previous) {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: "dictationProvider")
        XCTAssertEqual(AppSettings.dictationProvider, .openai)
        AppSettings.transcriptionModel = .mini
        AppSettings.dictationProvider = .openrouter
        XCTAssertEqual(AppSettings.dictationProvider, .openrouter)
        XCTAssertEqual(AppSettings.effectiveTranscriptionModel, .full)
        XCTAssertNotEqual(DictationProvider.openai.keychainAccount, DictationProvider.openrouter.keychainAccount)
        AppSettings.dictationProvider = .openai
        XCTAssertEqual(AppSettings.effectiveTranscriptionModel, .mini)
        defaults.set("unknown", forKey: "dictationProvider")
        XCTAssertEqual(AppSettings.dictationProvider, .openai)
    }

    func testTranscriptionModelDefaultsToFullQualityModel() {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: "transcriptionModel")
        defer {
            if let previous {
                defaults.set(previous, forKey: "transcriptionModel")
            } else {
                defaults.removeObject(forKey: "transcriptionModel")
            }
        }

        defaults.removeObject(forKey: "transcriptionModel")

        XCTAssertEqual(AppSettings.transcriptionModel, .full)
    }

    func testLeavingChatReturnsToThePreviousMode() {
        withSavedMode {
            for mode in [ModeOverride.auto, .prose] {
                AppSettings.modeOverride = mode
                AppSettings.modeOverride = .chat
                AppSettings.modeOverride = .chat
                XCTAssertEqual(AppSettings.modeOverride, .chat)
                XCTAssertEqual(AppSettings.modeBeforeChat, mode)
            }
        }
    }

    func testRemovedCommandModeDoesNotTurnOnChat() {
        withSavedMode {
            UserDefaults.standard.set("command", forKey: "modeOverride")
            XCTAssertEqual(AppSettings.modeOverride, .auto)
            AppSettings.modeOverride = .chat
            XCTAssertEqual(AppSettings.modeBeforeChat, .auto)
        }
    }

    private func withSavedMode(_ body: () -> Void) {
        let defaults = UserDefaults.standard
        let keys = ["modeOverride", "modeBeforeChat", "forceProseMode"]
        let previous = keys.map { defaults.object(forKey: $0) }
        defer { for (key, value) in zip(keys, previous) { defaults.set(value, forKey: key) } }
        keys.forEach(defaults.removeObject)
        body()
    }

    func testIgnoreRecordHotkeyDefaultsOffAndPersists() {
        AppSettings.ignoreRecordHotkey = false
        XCTAssertFalse(AppSettings.ignoreRecordHotkey)

        AppSettings.ignoreRecordHotkey = true
        XCTAssertTrue(AppSettings.ignoreRecordHotkey)

        AppSettings.ignoreRecordHotkey = false
    }

    func testRecordingSoundsDefaultAndPersist() {
        let defaults = UserDefaults.standard
        let keys = ["startSound", "stopSound", "errorSound"]
        let previous = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
        defer {
            for key in keys {
                if let value = previous[key] {
                    defaults.set(value, forKey: key)
                } else {
                    defaults.removeObject(forKey: key)
                }
            }
        }

        for key in keys { defaults.removeObject(forKey: key) }

        XCTAssertEqual(AppSettings.startSound, .tink)
        XCTAssertEqual(AppSettings.stopSound, .pop)
        XCTAssertEqual(AppSettings.errorSound, .funk)
        XCTAssertEqual(AppSettings.sound(for: .start), .tink)
        XCTAssertEqual(AppSettings.sound(for: .stop), .pop)
        XCTAssertEqual(AppSettings.sound(for: .error), .funk)

        AppSettings.startSound = .glass
        AppSettings.stopSound = .none
        AppSettings.errorSound = .sosumi

        XCTAssertEqual(AppSettings.startSound, .glass)
        XCTAssertEqual(AppSettings.stopSound, .none)
        XCTAssertEqual(AppSettings.errorSound, .sosumi)
        XCTAssertEqual(AppSettings.sound(for: .start), .glass)
        XCTAssertEqual(AppSettings.sound(for: .stop), .none)
        XCTAssertEqual(AppSettings.sound(for: .error), .sosumi)

        defaults.set("not-a-sound", forKey: "startSound")
        XCTAssertEqual(AppSettings.startSound, .tink)
    }
}
