// Tests/EventTextTests.swift — event copy: countdown, reachable weight and calm words.
import Foundation
import Testing
@testable import NuMacro

struct EventTextTests {
    private let bannedWords = ["error", "invalid", "failed", "unsafe", "warning", "hurry"]

    @Test func countdownUsesNameAndPlurals() {
        #expect(EventText.countdown(daysLeft: 45, name: "Sam's wedding") == "45 days to Sam's wedding")
        #expect(EventText.countdown(daysLeft: 2, name: "Sam's wedding") == "2 days to Sam's wedding")
        #expect(EventText.countdown(daysLeft: 1, name: "Sam's wedding") == "1 day to Sam's wedding")
        #expect(EventText.countdown(daysLeft: 0, name: "Sam's wedding") == "Today is Sam's wedding")
        #expect(EventText.countdown(daysLeft: 45, name: nil) == "45 days to your event")
        #expect(EventText.countdown(daysLeft: 45, name: "   ") == "45 days to your event")
    }

    @Test func reachableTextUsesNumbersAndDate() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let text = EventText.reachable(weightText: "79.0 kg", goalText: "76.0 kg", date: date)
        #expect(text.contains("79.0 kg"))
        #expect(text.contains("76.0 kg"))
        #expect(text.contains("At your plan's pace"))
    }

    @Test func passedTextUsesNameOrFallback() {
        #expect(
            EventText.eventPassed(trendText: "78.2 kg", name: "Sam's wedding")
                == "Sam's wedding has passed. Your trend weight is 78.2 kg."
        )
        #expect(
            EventText.eventPassed(trendText: "78.2 kg", name: "")
                == "Your event day has passed. Your trend weight is 78.2 kg."
        )
        #expect(
            EventText.eventPassed(trendText: "78.2 kg", name: nil)
                == "Your event day has passed. Your trend weight is 78.2 kg."
        )
    }

    @Test func eventWordsHaveNoEmDashOrHarshWords() {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        var lines = EventText.allLines
        lines += [
            EventText.countdown(daysLeft: 45, name: "Sam's wedding"),
            EventText.countdown(daysLeft: 1, name: nil),
            EventText.countdown(daysLeft: 0, name: "Sam's wedding"),
            EventText.reachable(weightText: "79.0 kg", goalText: "76.0 kg", date: date),
            EventText.eventPassed(trendText: "78.2 kg", name: "Sam's wedding"),
            EventText.eventPassed(trendText: "78.2 kg", name: nil)
        ]
        for line in lines {
            #expect(!line.contains("—"), "em-dash in \(line)")
            #expect(!line.contains("–"), "en-dash in \(line)")
            let lower = line.lowercased()
            for word in bannedWords {
                #expect(!lower.contains(word), "\(word) in \(line)")
            }
        }
    }
}
