import Foundation

/// A Zstandard (RFC 8878) decoder, for the KoColor catalog's `.kpkg` packs.
///
/// Apple's Compression framework has no zstd, so this decodes frames directly: raw, RLE and
/// compressed blocks, Huffman-coded literals, FSE-coded sequences and the optional XXH64
/// content checksum. Dictionaries aren't supported (the catalog doesn't use them).
public enum Zstd {
    public enum DecodeError: Error, Equatable {
        case notZstd
        case truncated
        case corrupt(String)
        case unsupported(String)
        case checksumMismatch
        case tooLarge
    }

    /// Decompresses every frame in `data`. `limit` guards against decompression bombs.
    public static func decompress(_ data: Data, limit: Int = 64 << 20) throws -> Data {
        guard data.count >= 4 else { throw DecodeError.notZstd }
        var input = ByteReader(Array(data))
        var output: [UInt8] = []
        var sawFrame = false
        while !input.isAtEnd {
            let magic = try input.readLE(4)
            if magic == 0xFD2F_B528 {
                var frame = FrameDecoder(limit: limit)
                try frame.decode(&input, into: &output)
                sawFrame = true
            } else if magic & 0xFFFF_FFF0 == 0x184D_2A50 {
                // A skippable frame: its size, then that many bytes to ignore.
                let size = Int(try input.readLE(4))
                try input.skip(size)
            } else {
                throw sawFrame ? DecodeError.corrupt("Unknown frame") : DecodeError.notZstd
            }
        }
        guard sawFrame else { throw DecodeError.notZstd }
        return Data(output)
    }

    /// Whether the data starts with the zstd frame magic number.
    public static func isZstd(_ data: Data) -> Bool {
        data.count >= 4 && Array(data.prefix(4)) == [0x28, 0xB5, 0x2F, 0xFD]
    }
}

// MARK: - Readers

/// Reads bytes forward, little endian.
struct ByteReader {
    let bytes: [UInt8]
    var position = 0

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    var isAtEnd: Bool { position >= bytes.count }
    var remaining: Int { bytes.count - position }

    mutating func readByte() throws -> UInt8 {
        guard position < bytes.count else { throw Zstd.DecodeError.truncated }
        defer { position += 1 }
        return bytes[position]
    }

    mutating func readLE(_ count: Int) throws -> UInt64 {
        guard count <= 8, position + count <= bytes.count else { throw Zstd.DecodeError.truncated }
        var value: UInt64 = 0
        for i in 0..<count { value |= UInt64(bytes[position + i]) << (8 * i) }
        position += count
        return value
    }

    mutating func slice(_ count: Int) throws -> ArraySlice<UInt8> {
        guard count >= 0, position + count <= bytes.count else { throw Zstd.DecodeError.truncated }
        defer { position += count }
        return bytes[position..<(position + count)]
    }

    mutating func skip(_ count: Int) throws {
        guard count >= 0, position + count <= bytes.count else { throw Zstd.DecodeError.truncated }
        position += count
    }
}

/// Reads a bitstream forward from the lowest bit, as FSE table headers are written.
struct ForwardBitReader {
    let bytes: ArraySlice<UInt8>
    var bitPosition = 0

    init(_ bytes: ArraySlice<UInt8>) { self.bytes = bytes }

    func peek(_ count: Int) -> Int {
        var value = 0
        for i in 0..<count {
            let bit = bitPosition + i
            let index = bytes.startIndex + bit / 8
            guard index < bytes.endIndex else { break }
            value |= Int((bytes[index] >> UInt8(bit % 8)) & 1) << i
        }
        return value
    }

    mutating func read(_ count: Int) -> Int {
        defer { bitPosition += count }
        return peek(count)
    }

    var bytesConsumed: Int { (bitPosition + 7) / 8 }
}

/// Reads a bitstream backward, from the highest set bit of the last byte, as zstd's entropy
/// coded streams are written. Reading past the start yields zeros, and `isOverflowed` says so.
struct BackwardBitReader {
    let bytes: ArraySlice<UInt8>
    /// Bits left to read; negative once the reader has gone past the start.
    var position: Int

    init(_ bytes: ArraySlice<UInt8>) throws {
        guard let last = bytes.last, last != 0 else { throw Zstd.DecodeError.corrupt("Bitstream has no end marker") }
        self.bytes = bytes
        // The highest set bit of the last byte is padding and marks where the data starts.
        let highBit = 7 - last.leadingZeroBitCount
        position = (bytes.count - 1) * 8 + highBit
    }

    private func bit(_ index: Int) -> Int {
        guard index >= 0 else { return 0 }
        return Int((bytes[bytes.startIndex + index / 8] >> UInt8(index % 8)) & 1)
    }

    /// The next `count` bits, most significant first, without consuming them.
    func peek(_ count: Int) -> Int {
        var value = 0
        for i in 0..<count { value = (value << 1) | bit(position - 1 - i) }
        return value
    }

    mutating func read(_ count: Int) -> Int {
        guard count > 0 else { return 0 }
        defer { position -= count }
        return peek(count)
    }

    var isOverflowed: Bool { position < 0 }
    var isFinished: Bool { position == 0 }
}

// MARK: - FSE

/// A finite state entropy decoding table.
struct FSETable {
    struct Entry {
        var symbol: Int
        var bits: Int
        var baseline: Int
    }

    var accuracyLog: Int
    var entries: [Entry]

    /// A table that always decodes one symbol, for RLE mode.
    static func rle(_ symbol: Int) -> FSETable {
        FSETable(accuracyLog: 0, entries: [Entry(symbol: symbol, bits: 0, baseline: 0)])
    }

    /// Builds a table from normalized probabilities, where -1 means "less than 1".
    init(probabilities: [Int], accuracyLog: Int) throws {
        let size = 1 << accuracyLog
        var table = [Entry](repeating: Entry(symbol: 0, bits: 0, baseline: 0), count: size)
        var next = [Int](repeating: 0, count: probabilities.count)
        var highThreshold = size - 1
        for (symbol, probability) in probabilities.enumerated() where probability == -1 {
            table[highThreshold].symbol = symbol
            highThreshold -= 1
            next[symbol] = 1
        }
        let step = (size >> 1) + (size >> 3) + 3
        let mask = size - 1
        var position = 0
        for (symbol, probability) in probabilities.enumerated() where probability > 0 {
            next[symbol] = probability
            for _ in 0..<probability {
                table[position].symbol = symbol
                repeat { position = (position + step) & mask } while position > highThreshold
            }
        }
        guard position == 0 else { throw Zstd.DecodeError.corrupt("FSE probabilities don't fill the table") }
        for index in 0..<size {
            let symbol = table[index].symbol
            let state = next[symbol]
            next[symbol] += 1
            let bits = accuracyLog - (Int.bitWidth - 1 - state.leadingZeroBitCount)
            table[index].bits = bits
            table[index].baseline = (state << bits) - size
        }
        self.accuracyLog = accuracyLog
        self.entries = table
    }

    private init(accuracyLog: Int, entries: [Entry]) {
        self.accuracyLog = accuracyLog
        self.entries = entries
    }

    /// Reads a table description. Returns the table and the number of bytes it took.
    static func read(_ bytes: ArraySlice<UInt8>, maxAccuracyLog: Int, maxSymbol: Int) throws -> (FSETable, Int) {
        var reader = ForwardBitReader(bytes)
        let accuracyLog = reader.read(4) + 5
        guard accuracyLog <= maxAccuracyLog else { throw Zstd.DecodeError.corrupt("FSE accuracy too high") }
        var remaining = (1 << accuracyLog) + 1
        var threshold = 1 << accuracyLog
        var bitCount = accuracyLog + 1
        var probabilities: [Int] = []
        var previousWasZero = false
        while remaining > 1 && probabilities.count <= maxSymbol {
            if previousWasZero {
                // Runs of zero-probability symbols: 2-bit repeat counts, 3 meaning "and more".
                var repeatFlag = 3
                while repeatFlag == 3 {
                    repeatFlag = reader.read(2)
                    probabilities += [Int](repeating: 0, count: repeatFlag)
                }
                guard probabilities.count <= maxSymbol else { break }
            }
            let maxSmall = (2 * threshold - 1) - remaining
            var value: Int
            let small = reader.peek(bitCount - 1)
            if small < maxSmall {
                value = small
                reader.bitPosition += bitCount - 1
            } else {
                value = reader.peek(bitCount)
                if value >= threshold { value -= maxSmall }
                reader.bitPosition += bitCount
            }
            let probability = value - 1
            remaining -= abs(probability)
            probabilities.append(probability)
            previousWasZero = probability == 0
            while remaining < threshold {
                bitCount -= 1
                threshold >>= 1
            }
        }
        guard remaining == 1, reader.bytesConsumed <= bytes.count else { throw Zstd.DecodeError.corrupt("Bad FSE table") }
        return (try FSETable(probabilities: probabilities, accuracyLog: accuracyLog), reader.bytesConsumed)
    }
}

/// One FSE decoder state.
struct FSEState {
    var table: FSETable
    var state: Int

    init(table: FSETable, reader: inout BackwardBitReader) {
        self.table = table
        state = reader.read(table.accuracyLog)
    }

    var symbol: Int { table.entries[state].symbol }

    mutating func update(_ reader: inout BackwardBitReader) {
        let entry = table.entries[state]
        state = entry.baseline + reader.read(entry.bits)
    }
}

// MARK: - Huffman

struct HuffmanTable {
    var maxBits: Int
    /// Indexed by the next `maxBits` bits: the symbol and how many bits it really used.
    var entries: [(symbol: UInt8, bits: Int)]

    /// Reads a Huffman tree description. Returns the table and the bytes it took.
    static func read(_ bytes: ArraySlice<UInt8>) throws -> (HuffmanTable, Int) {
        guard let header = bytes.first else { throw Zstd.DecodeError.truncated }
        var weights: [Int] = []
        let consumed: Int
        if header < 128 {
            // FSE-compressed weights.
            let size = Int(header)
            guard bytes.count >= 1 + size else { throw Zstd.DecodeError.truncated }
            let body = bytes.dropFirst().prefix(size)
            let (table, tableSize) = try FSETable.read(body, maxAccuracyLog: 6, maxSymbol: 255)
            var reader = try BackwardBitReader(body.dropFirst(tableSize))
            var first = FSEState(table: table, reader: &reader)
            var second = FSEState(table: table, reader: &reader)
            while weights.count < 255 {
                weights.append(first.symbol)
                first.update(&reader)
                if reader.isOverflowed { weights.append(second.symbol); break }
                weights.append(second.symbol)
                second.update(&reader)
                if reader.isOverflowed { weights.append(first.symbol); break }
            }
            consumed = 1 + size
        } else {
            // Weights stored directly, 4 bits each.
            let count = Int(header) - 127
            let size = (count + 1) / 2
            guard bytes.count >= 1 + size else { throw Zstd.DecodeError.truncated }
            for i in 0..<count {
                let byte = bytes[bytes.startIndex + 1 + i / 2]
                weights.append(Int(i % 2 == 0 ? byte >> 4 : byte & 0xF))
            }
            consumed = 1 + size
        }

        // The last symbol's weight is implied: it brings the total up to a power of two.
        let total = weights.reduce(0) { $0 + ($1 > 0 ? 1 << ($1 - 1) : 0) }
        guard total > 0 else { throw Zstd.DecodeError.corrupt("Empty Huffman tree") }
        let maxBits = (Int.bitWidth - total.leadingZeroBitCount - 1) + 1
        guard maxBits <= 11 else { throw Zstd.DecodeError.corrupt("Huffman tree too deep") }
        let left = (1 << maxBits) - total
        guard left > 0, left & (left - 1) == 0 else { throw Zstd.DecodeError.corrupt("Bad Huffman weights") }
        weights.append(Int.bitWidth - left.leadingZeroBitCount)

        // Codes go to the lowest weights first, then by symbol value.
        var entries = [(symbol: UInt8, bits: Int)](repeating: (0, 0), count: 1 << maxBits)
        var index = 0
        for weight in 1...maxBits {
            for (symbol, w) in weights.enumerated() where w == weight {
                let bits = maxBits + 1 - weight
                let span = 1 << (maxBits - bits)
                guard index + span <= entries.count else { throw Zstd.DecodeError.corrupt("Huffman table overflow") }
                for i in index..<(index + span) { entries[i] = (UInt8(symbol), bits) }
                index += span
            }
        }
        return (HuffmanTable(maxBits: maxBits, entries: entries), consumed)
    }

    func decode(_ stream: ArraySlice<UInt8>, count: Int, into output: inout [UInt8]) throws {
        var reader = try BackwardBitReader(stream)
        for _ in 0..<count {
            let entry = entries[reader.peek(maxBits)]
            output.append(entry.symbol)
            reader.position -= entry.bits
        }
        guard reader.isFinished else { throw Zstd.DecodeError.corrupt("Huffman stream length mismatch") }
    }
}

// MARK: - Frames and blocks

private let literalsLengthBase: [(base: Int, bits: Int)] =
    (0..<16).map { ($0, 0) } + [
        (16, 1), (18, 1), (20, 1), (22, 1), (24, 2), (28, 2), (32, 3), (40, 3), (48, 4), (64, 6),
        (128, 7), (256, 8), (512, 9), (1024, 10), (2048, 11), (4096, 12), (8192, 13), (16384, 14),
        (32768, 15), (65536, 16),
    ]

private let matchLengthBase: [(base: Int, bits: Int)] =
    (0..<32).map { ($0 + 3, 0) } + [
        (35, 1), (37, 1), (39, 1), (41, 1), (43, 2), (47, 2), (51, 3), (59, 3), (67, 4), (83, 4),
        (99, 5), (131, 7), (259, 8), (515, 9), (1027, 10), (2051, 11), (4099, 12), (8195, 13),
        (16387, 14), (32771, 15), (65539, 16),
    ]

private let defaultLiteralsLength = [4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1]
private let defaultMatchLength = [1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1]
private let defaultOffset = [1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1]

/// Decodes one frame. Tables and repeat offsets carry over between its blocks.
private struct FrameDecoder {
    let limit: Int
    var huffman: HuffmanTable?
    var literalsLengthTable: FSETable?
    var offsetTable: FSETable?
    var matchLengthTable: FSETable?
    var repeatOffsets = [1, 4, 8]

    init(limit: Int) { self.limit = limit }

    mutating func decode(_ input: inout ByteReader, into output: inout [UInt8]) throws {
        let frameStart = output.count
        let descriptor = try input.readByte()
        let contentSizeFlag = Int(descriptor >> 6)
        let singleSegment = descriptor & 0x20 != 0
        let hasChecksum = descriptor & 0x04 != 0
        let dictionaryFlag = Int(descriptor & 0x03)
        guard descriptor & 0x08 == 0 else { throw Zstd.DecodeError.corrupt("Reserved bit set") }
        if !singleSegment { _ = try input.readByte() }   // Window size; the whole frame stays in memory.
        let dictionaryBytes = [0, 1, 2, 4][dictionaryFlag]
        if dictionaryBytes > 0, try input.readLE(dictionaryBytes) != 0 {
            throw Zstd.DecodeError.unsupported("Dictionaries")
        }
        let contentSizeBytes = [singleSegment ? 1 : 0, 2, 4, 8][contentSizeFlag]
        var contentSize: Int?
        if contentSizeBytes > 0 {
            let raw = Int(try input.readLE(contentSizeBytes))
            contentSize = contentSizeBytes == 2 ? raw + 256 : raw
            if let contentSize, contentSize > limit { throw Zstd.DecodeError.tooLarge }
        }

        var last = false
        while !last {
            let header = Int(try input.readLE(3))
            last = header & 1 == 1
            let type = (header >> 1) & 3
            let size = header >> 3
            switch type {
            case 0:
                output += try input.slice(size)
            case 1:
                output += [UInt8](repeating: try input.readByte(), count: size)
            case 2:
                try decompressBlock(try input.slice(size), into: &output)
            default:
                throw Zstd.DecodeError.corrupt("Reserved block type")
            }
            guard output.count - frameStart <= limit else { throw Zstd.DecodeError.tooLarge }
        }

        if let contentSize, output.count - frameStart != contentSize {
            throw Zstd.DecodeError.corrupt("Content size mismatch")
        }
        if hasChecksum {
            let expected = UInt32(try input.readLE(4))
            let actual = UInt32(truncatingIfNeeded: XXH64.hash(output[frameStart...]))
            guard expected == actual else { throw Zstd.DecodeError.checksumMismatch }
        }
    }

    // MARK: Compressed blocks

    mutating func decompressBlock(_ block: ArraySlice<UInt8>, into output: inout [UInt8]) throws {
        var reader = ByteReader(Array(block))
        let literals = try readLiterals(&reader)
        try executeSequences(&reader, literals: literals, into: &output)
    }

    mutating func readLiterals(_ reader: inout ByteReader) throws -> [UInt8] {
        let first = Int(try reader.readByte())
        let type = first & 3
        let sizeFormat = (first >> 2) & 3
        switch type {
        case 0, 1:
            let size: Int
            switch sizeFormat {
            case 0, 2: size = first >> 3
            case 1: size = (first >> 4) + (Int(try reader.readByte()) << 4)
            default: size = (first >> 4) + (Int(try reader.readLE(2)) << 4)
            }
            if type == 0 { return Array(try reader.slice(size)) }
            return [UInt8](repeating: try reader.readByte(), count: size)
        default:
            let headerBytes = [3, 3, 4, 5][sizeFormat]
            let sizeBits = [10, 10, 14, 18][sizeFormat]
            let streams = sizeFormat == 0 ? 1 : 4
            let rest = Int(try reader.readLE(headerBytes - 1))
            let header = first | (rest << 8)
            let mask = (1 << sizeBits) - 1
            let regenerated = (header >> 4) & mask
            let compressed = (header >> (4 + sizeBits)) & mask
            var body = try reader.slice(compressed)
            if type == 2 {
                let (table, used) = try HuffmanTable.read(body)
                huffman = table
                body = body.dropFirst(used)
            }
            guard let huffman else { throw Zstd.DecodeError.corrupt("Treeless literals without a table") }
            var literals: [UInt8] = []
            literals.reserveCapacity(regenerated)
            if streams == 1 {
                try huffman.decode(body, count: regenerated, into: &literals)
            } else {
                guard body.count >= 6 else { throw Zstd.DecodeError.truncated }
                var jump = ByteReader(Array(body.prefix(6)))
                let sizes = [Int(try jump.readLE(2)), Int(try jump.readLE(2)), Int(try jump.readLE(2))]
                let fourth = body.count - 6 - sizes.reduce(0, +)
                guard fourth >= 0 else { throw Zstd.DecodeError.corrupt("Bad jump table") }
                let perStream = (regenerated + 3) / 4
                var start = body.startIndex + 6
                for (index, size) in (sizes + [fourth]).enumerated() {
                    let count = index < 3 ? perStream : regenerated - 3 * perStream
                    try huffman.decode(body[start..<(start + size)], count: count, into: &literals)
                    start += size
                }
            }
            return literals
        }
    }

    mutating func executeSequences(_ reader: inout ByteReader, literals: [UInt8], into output: inout [UInt8]) throws {
        let first = Int(try reader.readByte())
        let count: Int
        switch first {
        case 0: count = 0
        case ..<128: count = first
        case ..<255: count = ((first - 128) << 8) + Int(try reader.readByte())
        default: count = Int(try reader.readLE(2)) + 0x7F00
        }
        guard count > 0 else {
            output += literals
            return
        }

        let modes = Int(try reader.readByte())
        guard modes & 3 == 0 else { throw Zstd.DecodeError.corrupt("Reserved sequence mode bits") }
        literalsLengthTable = try table(mode: modes >> 6, reader: &reader, previous: literalsLengthTable,
                                        defaults: defaultLiteralsLength, defaultLog: 6, maxLog: 9, maxSymbol: 35)
        offsetTable = try table(mode: (modes >> 4) & 3, reader: &reader, previous: offsetTable,
                                defaults: defaultOffset, defaultLog: 5, maxLog: 8, maxSymbol: 31)
        matchLengthTable = try table(mode: (modes >> 2) & 3, reader: &reader, previous: matchLengthTable,
                                     defaults: defaultMatchLength, defaultLog: 6, maxLog: 9, maxSymbol: 52)
        guard let literalsLengthTable, let offsetTable, let matchLengthTable else {
            throw Zstd.DecodeError.corrupt("Missing sequence tables")
        }

        var bits = try BackwardBitReader(reader.bytes[reader.position...])
        var literalsLengthState = FSEState(table: literalsLengthTable, reader: &bits)
        var offsetState = FSEState(table: offsetTable, reader: &bits)
        var matchLengthState = FSEState(table: matchLengthTable, reader: &bits)

        var literalIndex = 0
        for index in 0..<count {
            let offsetCode = offsetState.symbol
            let matchCode = matchLengthState.symbol
            let literalsCode = literalsLengthState.symbol
            guard offsetCode <= 31, matchCode < matchLengthBase.count, literalsCode < literalsLengthBase.count else {
                throw Zstd.DecodeError.corrupt("Sequence code out of range")
            }
            let offsetValue = (1 << offsetCode) + bits.read(offsetCode)
            let matchLength = matchLengthBase[matchCode].base + bits.read(matchLengthBase[matchCode].bits)
            let literalsLength = literalsLengthBase[literalsCode].base + bits.read(literalsLengthBase[literalsCode].bits)
            if index < count - 1 {
                literalsLengthState.update(&bits)
                matchLengthState.update(&bits)
                offsetState.update(&bits)
            }

            let offset = resolveOffset(offsetValue, literalsLength: literalsLength)

            guard literalIndex + literalsLength <= literals.count else { throw Zstd.DecodeError.corrupt("Literals overrun") }
            output += literals[literalIndex..<(literalIndex + literalsLength)]
            literalIndex += literalsLength

            guard offset > 0, offset <= output.count else { throw Zstd.DecodeError.corrupt("Match offset out of range") }
            guard output.count + matchLength <= limit else { throw Zstd.DecodeError.tooLarge }
            // Copy one byte at a time: a match may overlap the bytes it's producing.
            var source = output.count - offset
            for _ in 0..<matchLength {
                output.append(output[source])
                source += 1
            }
        }
        guard bits.isFinished else { throw Zstd.DecodeError.corrupt("Sequence bitstream length mismatch") }
        output += literals[literalIndex...]
    }

    /// Turns an offset value into a distance, using and updating the three repeat offsets.
    mutating func resolveOffset(_ value: Int, literalsLength: Int) -> Int {
        if value > 3 {
            let offset = value - 3
            repeatOffsets = [offset, repeatOffsets[0], repeatOffsets[1]]
            return offset
        }
        let index = literalsLength == 0 ? value : value - 1   // 0, 1, 2 or 3
        switch index {
        case 0:
            return repeatOffsets[0]
        case 1:
            let offset = repeatOffsets[1]
            repeatOffsets = [offset, repeatOffsets[0], repeatOffsets[2]]
            return offset
        case 2:
            let offset = repeatOffsets[2]
            repeatOffsets = [offset, repeatOffsets[0], repeatOffsets[1]]
            return offset
        default:
            let offset = repeatOffsets[0] - 1
            repeatOffsets = [offset, repeatOffsets[0], repeatOffsets[1]]
            return offset
        }
    }

    func table(mode: Int, reader: inout ByteReader, previous: FSETable?, defaults: [Int], defaultLog: Int,
               maxLog: Int, maxSymbol: Int) throws -> FSETable {
        switch mode {
        case 0:
            return try FSETable(probabilities: defaults, accuracyLog: defaultLog)
        case 1:
            let symbol = Int(try reader.readByte())
            guard symbol <= maxSymbol else { throw Zstd.DecodeError.corrupt("RLE symbol out of range") }
            return .rle(symbol)
        case 2:
            let (table, used) = try FSETable.read(reader.bytes[reader.position...], maxAccuracyLog: maxLog, maxSymbol: maxSymbol)
            try reader.skip(used)
            return table
        default:
            guard let previous else { throw Zstd.DecodeError.corrupt("Repeat mode without a previous table") }
            return previous
        }
    }
}

// MARK: - XXH64

/// xxHash64, for zstd's content checksum.
enum XXH64 {
    private static let p1: UInt64 = 0x9E37_79B1_85EB_CA87
    private static let p2: UInt64 = 0xC2B2_AE3D_27D4_EB4F
    private static let p3: UInt64 = 0x1656_67B1_9E37_79F9
    private static let p4: UInt64 = 0x85EB_CA77_C2B2_AE63
    private static let p5: UInt64 = 0x27D4_EB2F_1656_67C5

    private static func rotl(_ x: UInt64, _ r: UInt64) -> UInt64 { (x << r) | (x >> (64 - r)) }

    private static func round(_ acc: UInt64, _ input: UInt64) -> UInt64 {
        rotl(acc &+ input &* p2, 31) &* p1
    }

    private static func merge(_ acc: UInt64, _ value: UInt64) -> UInt64 {
        (acc ^ round(0, value)) &* p1 &+ p4
    }

    static func hash<C: Collection>(_ data: C, seed: UInt64 = 0) -> UInt64 where C.Element == UInt8, C.Index == Int {
        let bytes = data
        let length = bytes.count
        var index = bytes.startIndex
        let end = bytes.endIndex

        func read64(_ i: Int) -> UInt64 {
            var v: UInt64 = 0
            for k in 0..<8 { v |= UInt64(bytes[i + k]) << (8 * UInt64(k)) }
            return v
        }
        func read32(_ i: Int) -> UInt64 {
            var v: UInt64 = 0
            for k in 0..<4 { v |= UInt64(bytes[i + k]) << (8 * UInt64(k)) }
            return v
        }

        var h: UInt64
        if length >= 32 {
            var v1 = seed &+ p1 &+ p2
            var v2 = seed &+ p2
            var v3 = seed
            var v4 = seed &- p1
            while end - index >= 32 {
                v1 = round(v1, read64(index))
                v2 = round(v2, read64(index + 8))
                v3 = round(v3, read64(index + 16))
                v4 = round(v4, read64(index + 24))
                index += 32
            }
            h = rotl(v1, 1) &+ rotl(v2, 7) &+ rotl(v3, 12) &+ rotl(v4, 18)
            h = merge(h, v1)
            h = merge(h, v2)
            h = merge(h, v3)
            h = merge(h, v4)
        } else {
            h = seed &+ p5
        }
        h = h &+ UInt64(length)
        while end - index >= 8 {
            h ^= round(0, read64(index))
            h = rotl(h, 27) &* p1 &+ p4
            index += 8
        }
        if end - index >= 4 {
            h ^= read32(index) &* p1
            h = rotl(h, 23) &* p2 &+ p3
            index += 4
        }
        while index < end {
            h ^= UInt64(bytes[index]) &* p5
            h = rotl(h, 11) &* p1
            index += 1
        }
        h ^= h >> 33
        h = h &* p2
        h ^= h >> 29
        h = h &* p3
        h ^= h >> 32
        return h
    }
}
