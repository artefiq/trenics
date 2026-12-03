import Foundation
import Compression

nonisolated enum GzipError: Error, LocalizedError {
    case invalidHeader
    case decompressionFailed

    var errorDescription: String? {
        switch self {
        case .invalidHeader: return String(localized: "The downloaded report segment was not valid gzip data.")
        case .decompressionFailed: return String(localized: "Failed to decompress the report segment.")
        }
    }
}

/// Minimal gzip reader: strips the gzip container and inflates the raw DEFLATE
/// stream using Apple's Compression framework (COMPRESSION_ZLIB decodes raw deflate).
nonisolated enum Gzip {
    static func decompress(_ data: Data) throws -> Data {
        guard data.count > 18 else { throw GzipError.invalidHeader }
        let bytes = [UInt8](data)
        guard bytes[0] == 0x1f, bytes[1] == 0x8b else { throw GzipError.invalidHeader }

        let flg = bytes[3]
        var offset = 10
        if flg & 0x04 != 0 { // FEXTRA
            guard offset + 2 <= bytes.count else { throw GzipError.invalidHeader }
            let xlen = Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
            offset += 2 + xlen
        }
        if flg & 0x08 != 0 { // FNAME
            while offset < bytes.count, bytes[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flg & 0x10 != 0 { // FCOMMENT
            while offset < bytes.count, bytes[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flg & 0x02 != 0 { // FHCRC
            offset += 2
        }
        guard offset < data.count - 8 else { throw GzipError.invalidHeader }
        let deflateData = data.subdata(in: offset..<(data.count - 8))

        // The trailer's last four bytes hold the uncompressed size (mod 2^32).
        // One byte of headroom tells a complete result from a full buffer.
        let trailer = bytes[(bytes.count - 4)...]
        let statedSize = trailer.reversed().reduce(0) { ($0 << 8) | Int($1) }
        var bufferSize = max(statedSize + 1, deflateData.count * 4, 65536)
        let maxBufferSize = 1_000_000_000

        while bufferSize <= maxBufferSize {
            var destinationBuffer = [UInt8](repeating: 0, count: bufferSize)
            let decodedSize = deflateData.withUnsafeBytes { (srcPtr: UnsafeRawBufferPointer) -> Int in
                guard let srcBase = srcPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(
                    &destinationBuffer, bufferSize,
                    srcBase, deflateData.count,
                    nil, COMPRESSION_ZLIB
                )
            }
            // compression_decode_buffer stops quietly when the buffer is full,
            // so a full buffer means "try a bigger one", not success.
            if decodedSize > 0 && decodedSize < bufferSize {
                return Data(destinationBuffer[0..<decodedSize])
            }
            bufferSize *= 4
        }
        throw GzipError.decompressionFailed
    }
}

// MARK: - Compression

nonisolated extension Gzip {
    /// Wraps raw deflate output in a minimal gzip header and trailer. Used by
    /// demo mode, which serves its reports the same way Apple does.
    static func compress(_ data: Data) -> Data {
        let capacity = max(data.count + 1024, 64)
        var buffer = [UInt8](repeating: 0, count: capacity)
        let size = data.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> Int in
            guard let base = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_encode_buffer(&buffer, capacity, base, data.count, nil, COMPRESSION_ZLIB)
        }
        var out = Data([0x1f, 0x8b, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xff])
        out.append(contentsOf: buffer[0..<size])
        out.append(contentsOf: littleEndian(crc32(data)))
        out.append(contentsOf: littleEndian(UInt32(truncatingIfNeeded: data.count)))
        return out
    }

    private static func littleEndian(_ value: UInt32) -> [UInt8] {
        (0..<4).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
    }

    private static let crcTable: [UInt32] = (0..<256).map { index in
        var c = UInt32(index)
        for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }
}
