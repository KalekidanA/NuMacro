// NuMacroKit/Tests/NuMacroKitTests/BarcodeTests.swift — barcode check digits, UPC-E expansion and normalising to food ids.
import Testing
@testable import NuMacroKit

struct BarcodeTests {
    @Test func upceExpandsToUpcaThenGetsLeadingZero() {
        #expect(Barcode.normalized("04252614") == "0042100005264")
        #expect(Barcode.foodID(for: "04252614") == "barcode:0042100005264")
    }

    @Test func twelveDigitsGetLeadingZero() {
        #expect(Barcode.normalized("012000161155") == "0012000161155")
    }

    @Test func thirteenDigitsStayTheSame() {
        #expect(Barcode.normalized("0012000161155") == "0012000161155")
    }

    @Test func ean8StaysEightDigits() {
        #expect(Barcode.normalized("96385074") == "96385074")
    }

    @Test func wrongCheckDigitIsRefused() {
        #expect(Barcode.normalized("012000161154") == nil)
        #expect(Barcode.normalized("0012000161154") == nil)
        #expect(Barcode.normalized("96385075") == nil)
        #expect(Barcode.normalized("04252613") == nil)
    }

    @Test func otherLengthsAndCharactersAreRefused() {
        #expect(Barcode.normalized("") == nil)
        #expect(Barcode.normalized("12345") == nil)
        #expect(Barcode.normalized("01200016115a") == nil)
        #expect(Barcode.normalized("0120001611550") == nil)
        #expect(Barcode.normalized(" 012000161155 ") == "0012000161155")
    }
}
