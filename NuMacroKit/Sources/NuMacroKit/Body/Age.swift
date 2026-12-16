// NuMacroKit/Sources/NuMacroKit/Body/Age.swift — whole years between a birth date and a day.
import Foundation

public enum Age {
    /// Completed years of age on `date`, using the given calendar.
    public static func years(birthDate: Date, on date: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.year], from: birthDate, to: date).year ?? 0
    }
}
