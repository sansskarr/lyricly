import AppKit
import Testing
@testable import Lyricly

@Suite @MainActor
struct BrandIdentityTests {
    @Test func approvedBrandLoadsFromPackagedResources() throws {
        let image = try #require(LyriclyBrand.image)
        let data = try #require(image.tiffRepresentation)
        let bitmap = try #require(NSBitmapImageRep(data: data))
        #expect(bitmap.pixelsWide >= 1024)
        #expect(bitmap.pixelsWide == bitmap.pixelsHigh)
        #expect(bitmap.hasAlpha)
        let corner = try #require(bitmap.colorAt(x: 0, y: 0))
        let centre = try #require(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2))
        #expect(corner.alphaComponent < 0.01)
        #expect(centre.alphaComponent > 0.99)
    }
}
