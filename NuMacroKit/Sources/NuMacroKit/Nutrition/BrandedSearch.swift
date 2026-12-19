// NuMacroKit/Sources/NuMacroKit/Nutrition/BrandedSearch.swift — finds branded foods in memory and answers barcodes offline.
import Foundation

/// Builds its index once. Rules are in plan 2.11 "Branded types".
public struct BrandedSearch: Sendable {
    private let rows: [BrandedRow]
    private let barcodeRows: [String: Int32]
    private let nameWordCounts: [Int32]
    private let nameIndex: WordIndex
    private let brandIndex: WordIndex

    public init(rows: [BrandedRow]) {
        self.rows = rows
        var barcodes: [String: Int32] = [:]
        barcodes.reserveCapacity(rows.count)
        var counts: [Int32] = []
        counts.reserveCapacity(rows.count)
        var nameMap: [String: Int] = [:]
        nameMap.reserveCapacity(12_000)
        var nameLists: [[Int32]] = []
        nameLists.reserveCapacity(12_000)
        var brandMap: [String: Int] = [:]
        brandMap.reserveCapacity(9_000)
        var brandLists: [[Int32]] = []
        brandLists.reserveCapacity(9_000)
        var brandCache: [String: Tokenized] = [:]
        brandCache.reserveCapacity(11_000)
        for (offset, row) in rows.enumerated() {
            let rowIndex = Int32(offset)
            if barcodes[row.barcode] == nil {
                barcodes[row.barcode] = rowIndex
            }
            let name = Self.tokenize(row.name)
            counts.append(Int32(name.count))
            Self.insert(name, row: rowIndex, into: &nameMap, lists: &nameLists)
            let brand: Tokenized
            if let cached = brandCache[row.brand] {
                brand = cached
            } else {
                brand = Self.tokenize(row.brand)
                brandCache[row.brand] = brand
            }
            Self.insert(brand, row: rowIndex, into: &brandMap, lists: &brandLists)
        }
        barcodeRows = barcodes
        nameWordCounts = counts
        nameIndex = WordIndex(indexOf: nameMap, lists: nameLists)
        brandIndex = WordIndex(indexOf: brandMap, lists: brandLists)
    }

    /// Finds a food by barcode in the file, with or without leading zeros. Never uses the network.
    public func food(barcode: String) -> Food? {
        guard let code = Self.normalizedBarcode(barcode), let row = barcodeRows[code] else { return nil }
        return rows[Int(row)].food
    }

    /// Rows matching every query word, with the last word allowed as a prefix.
    /// Exact name starts come first, then foods the user logged before, then every query word matched by name
    /// before words matched only by brand.
    public func results(for query: String, limit: Int = 50, preferredIDs: Set<String> = []) -> [Food] {
        guard limit > 0 else { return [] }
        let queryWords = FoodSearch.words(in: query)
        guard !queryWords.isEmpty else { return [] }
        if queryWords.count == 1, queryWords[0].text.count <= 2 { return [] }

        struct WordHits {
            var inName: Set<Int32>
            var inBrand: Set<Int32>
        }
        var hits: [WordHits] = []
        hits.reserveCapacity(queryWords.count)
        for (offset, word) in queryWords.enumerated() {
            let isLast = offset == queryWords.count - 1
            var inName: Set<Int32> = []
            var inBrand: Set<Int32> = []
            nameIndex.collect(stem: word.stem, prefix: isLast ? word.text : nil, into: &inName)
            brandIndex.collect(stem: word.stem, prefix: isLast ? word.text : nil, into: &inBrand)
            if inName.isEmpty && inBrand.isEmpty { return [] }
            hits.append(WordHits(inName: inName, inBrand: inBrand))
        }

        struct Candidate {
            let row: Int32
            let brandOnly: Int
            let exactNameStart: Bool
            let preferred: Bool
        }
        var candidates = hits[0].inName
        candidates.formUnion(hits[0].inBrand)
        var matched: [Candidate] = []
        for row in candidates {
            var brandOnly = hits[0].inName.contains(row) ? 0 : 1
            var found = true
            for wordHits in hits.dropFirst() {
                if wordHits.inName.contains(row) { continue }
                if wordHits.inBrand.contains(row) {
                    brandOnly += 1
                    continue
                }
                found = false
                break
            }
            guard found else { continue }
            let rowValue = rows[Int(row)]
            let exact = FoodSearch.nameStartsWith(FoodSearch.words(in: rowValue.name), queryWords)
            matched.append(Candidate(
                row: row, brandOnly: brandOnly, exactNameStart: exact,
                preferred: preferredIDs.contains("barcode:\(rowValue.barcode)")
            ))
        }

        func tier(_ candidate: Candidate) -> Int {
            if candidate.exactNameStart { return 0 }
            if candidate.preferred { return 1 }
            return 2
        }
        matched.sort { left, right in
            let leftTier = tier(left), rightTier = tier(right)
            if leftTier != rightTier { return leftTier < rightTier }
            if left.brandOnly != right.brandOnly { return left.brandOnly < right.brandOnly }
            let leftWords = nameWordCounts[Int(left.row)]
            let rightWords = nameWordCounts[Int(right.row)]
            if leftWords != rightWords { return leftWords < rightWords }
            let leftRow = rows[Int(left.row)]
            let rightRow = rows[Int(right.row)]
            if leftRow.name != rightRow.name { return leftRow.name < rightRow.name }
            return leftRow.barcode < rightRow.barcode
        }
        return matched.prefix(limit).map { rows[Int($0.row)].food }
    }

    /// 13 digits with leading zeros, or nil when it can't be a branded barcode.
    static func normalizedBarcode(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.unicodeScalars.allSatisfy({ $0.value >= 48 && $0.value <= 57 })
        else { return nil }
        let significant = trimmed.drop { $0 == "0" }
        guard !significant.isEmpty, significant.count <= 13 else { return nil }
        return String(repeating: "0", count: 13 - significant.count) + significant
    }

    // MARK: Words

    private struct Tokenized {
        var unique: [String]
        var count: Int
    }

    @inline(__always)
    private static func insert(
        _ tokenized: Tokenized, row: Int32, into map: inout [String: Int], lists: inout [[Int32]]
    ) {
        for stem in tokenized.unique {
            if let existing = map[stem] {
                lists[existing].append(row)
            } else {
                map[stem] = lists.count
                lists.append([row])
            }
        }
    }

    /// The same word rules as `FoodSearch.words`, with a byte path for ASCII to keep indexing fast.
    private static func tokenize(_ text: String) -> Tokenized {
        var isASCII = true
        for byte in text.utf8 where byte >= 0x80 {
            isASCII = false
            break
        }
        if !isASCII {
            let all = FoodSearch.words(in: text).map(\.stem)
            return Tokenized(unique: unique(all), count: all.count)
        }
        if let result = text.utf8.withContiguousStorageIfAvailable({ tokenizeASCII($0) }) {
            return result
        }
        let bytes = Array(text.utf8)
        return bytes.withUnsafeBufferPointer { tokenizeASCII($0) }
    }

    private static func tokenizeASCII(_ bytes: UnsafeBufferPointer<UInt8>) -> Tokenized {
        var uniqueStems: [String] = []
        var count = 0
        var word: [UInt8] = []
        word.reserveCapacity(24)
        var offset = 0
        while offset < bytes.count {
            let byte = bytes[offset]
            if byte >= 0x41 && byte <= 0x5A {
                word.append(byte + 32)
            } else if (byte >= 0x61 && byte <= 0x7A) || (byte >= 0x30 && byte <= 0x39) {
                word.append(byte)
            } else if byte == 0x27 {
                // Apostrophes vanish.
            } else if !word.isEmpty {
                if let stem = stem(of: word) {
                    count += 1
                    if !uniqueStems.contains(stem) { uniqueStems.append(stem) }
                }
                word.removeAll(keepingCapacity: true)
            }
            offset += 1
        }
        if !word.isEmpty, let stem = stem(of: word) {
            if !uniqueStems.contains(stem) { uniqueStems.append(stem) }
            count += 1
        }
        return Tokenized(unique: uniqueStems, count: count)
    }

    private static func unique(_ stems: [String]) -> [String] {
        var result: [String] = []
        result.reserveCapacity(stems.count)
        for stem in stems where !result.contains(stem) {
            result.append(stem)
        }
        return result
    }

    /// The stem for an ASCII word, or nil for an ignored word.
    @inline(__always)
    private static func stem(of bytes: [UInt8]) -> String? {
        let count = bytes.count
        switch count {
        case 1:
            if bytes[0] == 0x61 { return nil }
        case 2:
            let first = bytes[0], second = bytes[1]
            if (first == 0x69 && second == 0x6E) || (first == 0x6F && second == 0x66)
                || (first == 0x6F && second == 0x72) { return nil }
        case 3:
            if bytes[0] == 0x61 && bytes[1] == 0x6E && bytes[2] == 0x64 { return nil }
            if bytes[0] == 0x74 && bytes[1] == 0x68 && bytes[2] == 0x65 { return nil }
        case 4:
            if bytes[0] == 0x77 && bytes[1] == 0x69 && bytes[2] == 0x74 && bytes[3] == 0x68 { return nil }
        default:
            break
        }
        let last = bytes[count - 1]
        if count > 4, bytes[count - 3] == 0x69, bytes[count - 2] == 0x65, last == 0x73 {
            return String(decoding: bytes[0..<(count - 3)], as: UTF8.self) + "y"
        }
        if count > 4, bytes[count - 2] == 0x69, last == 0x65 {
            return String(decoding: bytes[0..<(count - 2)], as: UTF8.self) + "y"
        }
        if count > 4, bytes[count - 3] == 0x6F, bytes[count - 2] == 0x65, last == 0x73 {
            return String(decoding: bytes[0..<(count - 2)], as: UTF8.self)
        }
        if count > 3, last == 0x73 {
            let previous = bytes[count - 2]
            if previous != 0x73 && previous != 0x75 {
                return String(decoding: bytes[0..<(count - 1)], as: UTF8.self)
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }
}

/// Sorted stems with a flat list of row indexes for each, to keep memory small.
private struct WordIndex: Sendable {
    let keys: [String]
    /// `keys.count + 1` values: the start and end of each key's postings.
    let offsets: [Int32]
    let postings: [Int32]

    init(indexOf: [String: Int], lists: [[Int32]]) {
        let sortedKeys = indexOf.keys.sorted()
        keys = sortedKeys
        var starts: [Int32] = []
        starts.reserveCapacity(sortedKeys.count + 1)
        var flat: [Int32] = []
        flat.reserveCapacity(lists.reduce(0) { $0 + $1.count })
        var total = 0
        starts.append(0)
        for key in sortedKeys {
            if let listIndex = indexOf[key] {
                let list = lists[listIndex]
                flat.append(contentsOf: list)
                total += list.count
            }
            starts.append(Int32(total))
        }
        offsets = starts
        postings = flat
    }

    func collect(stem: String, prefix: String?, into rows: inout Set<Int32>) {
        if let range = exactRange(for: stem) {
            for index in range {
                rows.insert(postings[index])
            }
        }
        guard let prefix, !prefix.isEmpty else { return }
        var keyIndex = lowerBound(prefix)
        while keyIndex < keys.count, keys[keyIndex].hasPrefix(prefix) {
            for index in Int(offsets[keyIndex])..<Int(offsets[keyIndex + 1]) {
                rows.insert(postings[index])
            }
            keyIndex += 1
        }
    }

    private func exactRange(for key: String) -> Range<Int>? {
        var low = 0
        var high = keys.count
        while low < high {
            let mid = (low + high) / 2
            if keys[mid] < key {
                low = mid + 1
            } else {
                high = mid
            }
        }
        guard low < keys.count, keys[low] == key else { return nil }
        return Int(offsets[low])..<Int(offsets[low + 1])
    }

    private func lowerBound(_ key: String) -> Int {
        var low = 0
        var high = keys.count
        while low < high {
            let mid = (low + high) / 2
            if keys[mid] < key {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return low
    }
}
