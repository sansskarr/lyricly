import Foundation
import AppKit
import Testing
@testable import Lyricly

struct StudioSettingsTests {
    @MainActor @Test func typographyVoicesResolveDistinctFontsAndPreservePreferences() throws {
        var resolved = Set<String>()
        for voice in StudioTypography.allCases {
            if let name = voice.fontName { #expect(NSFont(name: name, size: 48) != nil) }
            resolved.insert(voice.nativeFont(size: 48).fontName)
            let restored = try JSONDecoder().decode(StudioTypography.self, from: JSONEncoder().encode(voice))
            #expect(restored == voice)
        }
        #expect(resolved.count == StudioTypography.allCases.count)
        for legacy in ["modern", "rounded", "editorial", "mono"] {
            #expect(StudioTypography(rawValue: legacy) != nil)
        }
    }

    @Test func albumAndCuratedColourControlsHaveDistinctWorkingEndpoints() {
        var quiet = StudioSettings()
        quiet.colourStrength = 0
        var full = quiet
        full.colourStrength = 1
        #expect(quiet.artworkSaturation(for: .album, atmosphere: .soft) == 0)
        #expect(full.artworkSaturation(for: .album, atmosphere: .soft) == 0.9)
        #expect(quiet.artworkOpacity(for: .album) == 0.25)
        #expect(full.artworkOpacity(for: .album) == 1)
        for palette in StudioPalette.allCases where palette != .album {
            #expect(quiet.colourOverlayOpacity(for: palette) == 0)
            #expect(full.colourOverlayOpacity(for: palette) == 0.72)
            #expect(full.artworkOpacity(for: palette) == 1)
        }
        #expect(full.artworkSaturation(for: .monochrome, atmosphere: .soft) == 0)
        for background in [StudioBackground.wash, .ink] {
            quiet.background = background
            full.background = background
            for palette in StudioPalette.allCases {
                #expect(quiet.colourOverlayOpacity(for: palette) == full.colourOverlayOpacity(for: palette))
                #expect(quiet.artworkOpacity(for: palette) == full.artworkOpacity(for: palette))
            }
        }
    }

    @Test func olderSettingsMigrateWithoutLosingDefaults() throws {
        let settings = try JSONDecoder().decode(StudioSettings.self, from: Data("{}".utf8))
        #expect(settings == StudioSettings())
        let future = try JSONDecoder().decode(StudioSettings.self, from: Data(#"{"background":"future","motion":"future","textScale":1.1}"#.utf8))
        #expect(future.background == .artwork)
        #expect(future.motion == .full)
        #expect(future.textScale == 1.1)
    }

    @Test func slidersAreBoundedIncludingNonFiniteRuntimeValues() throws {
        var value = StudioSettings()
        value.textScale = .nan
        value.colourStrength = .infinity
        value.atmosphereStrength = -2
        #expect(value.normalized.textScale == 1)
        #expect(value.normalized.colourStrength == 0.8)
        #expect(value.normalized.atmosphereStrength == 0)
        let decoded = try JSONDecoder().decode(StudioSettings.self, from: Data(#"{"textScale":200,"colourStrength":-4,"atmosphereStrength":99}"#.utf8))
        #expect(decoded.textScale == 1.2)
        #expect(decoded.colourStrength == 0)
        #expect(decoded.atmosphereStrength == 1)
    }

    @Test func motionPreferenceNeverOverridesAccessibilityOrStillPreset() {
        var value = StudioSettings()
        for motion in StudioMotion.allCases {
            value.motion = motion
            for atmosphere in StudioAtmosphere.allCases {
                #expect(value.motionAmount(for: atmosphere, reducedMotion: true) == 0)
            }
            #expect(value.motionAmount(for: .still, reducedMotion: false) == 0)
        }
        value.motion = .gentle
        #expect(value.motionAmount(for: .halo, reducedMotion: false) == 0.45)
    }

    @Test func allCustomizationTravelsInOneBackwardCompatibleSnapshot() throws {
        let oldJSON = #"{"title":"Song","artist":"Artist","previousLine":"","currentLine":"the moon is listening","nextLine":"","activeWordIndex":1,"isPlaying":false,"isAmbient":false}"#
        var snapshot = try JSONDecoder().decode(LyricSnapshot.self, from: Data(oldJSON.utf8))
        #expect(snapshot.studioSettings == nil)
        var settings = StudioSettings()
        settings.background = .ink
        settings.composition = .reading
        settings.letterSpacing = .airy
        settings.letterCase = .uppercase
        settings.textScale = 1.15
        settings.colourStrength = 0.35
        settings.motion = .gentle
        settings.atmosphereStrength = 0.9
        snapshot.studioSettings = settings
        let restored = try JSONDecoder().decode(LyricSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(restored == snapshot)
        #expect(restored.studioSettings == settings)
        #expect(restored.currentLine == "the moon is listening")
        #expect(restored.activeWordIndex == 1)
    }

    @Test func caseChangesNeverRewriteCueSourceOrTokenOrder() {
        for line in ["keep your heart open", "दिल की बातें सुनो", "تم میرے ساتھ رہو"] {
            let original = line.split(whereSeparator: \.isWhitespace)
            let displayed = StudioLetterCase.uppercase.apply(line).split(whereSeparator: \.isWhitespace)
            #expect(original.count == displayed.count)
        }
    }

    @Test func fisheyeContextAlwaysContainsTheSungWordWithoutAnUnboundedSentence() {
        for density in StudioDensity.allCases {
            #expect(density.readingWindow(wordCount: 0, activeWord: 0).isEmpty)
            for focus in 0..<200 {
                let range = density.readingWindow(wordCount: 200, activeWord: focus)
                #expect(range.contains(focus))
                #expect(range.count <= 7)
                #expect(range.lowerBound >= 0 && range.upperBound <= 200)
            }
        }
    }
}
