import Foundation

// Newer versions of Messages leave `message.text` empty and keep the words inside
// `attributedBody`, an NSAttributedString saved in Apple's old "typedstream" format.
// The string sits right after the NSString class name: a "+" marker, a length, then UTF-8 bytes.
enum TypedStream {
    static func string(from data: Data) -> String? {
        let bytes = [UInt8](data)
        guard let start = find(Array("NSString".utf8), in: bytes) else { return nil }

        var i = start + 8
        let limit = min(bytes.count, i + 48)
        while i < limit && bytes[i] != 0x2B { i += 1 }
        i += 1
        guard i < bytes.count else { return nil }

        let length: Int
        switch bytes[i] {
        case 0x81:
            guard i + 2 < bytes.count else { return nil }
            length = Int(bytes[i + 1]) | Int(bytes[i + 2]) << 8
            i += 3
        case 0x82:
            guard i + 4 < bytes.count else { return nil }
            length = Int(bytes[i + 1]) | Int(bytes[i + 2]) << 8 | Int(bytes[i + 3]) << 16 | Int(bytes[i + 4]) << 24
            i += 5
        default:
            length = Int(bytes[i])
            i += 1
        }
        guard length > 0, i + length <= bytes.count else { return nil }
        return String(decoding: bytes[i..<(i + length)], as: UTF8.self)
    }

    private static func find(_ needle: [UInt8], in haystack: [UInt8]) -> Int? {
        guard haystack.count >= needle.count else { return nil }
        for i in 0...(haystack.count - needle.count) where haystack[i] == needle[0] {
            if Array(haystack[i..<(i + needle.count)]) == needle { return i }
        }
        return nil
    }
}
