//  Austausch zwischen JavaScript und Swift über den Speicher des Moduls.
//  Eingaben: Zeiger und Länge. Ergebnisse: Länge (UInt32, little endian), danach die Bytes.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

#if arch(wasm32)
@_expose(wasm, "sf_alloc")
@_cdecl("sf_alloc")
public func sfAlloc(_ count: Int32) -> UnsafeMutableRawPointer {
    .allocate(byteCount: max(1, Int(count)), alignment: 8)
}

@_expose(wasm, "sf_free")
@_cdecl("sf_free")
public func sfFree(_ pointer: UnsafeMutableRawPointer?) {
    pointer?.deallocate()
}
#endif

public enum Bridge {
    public static func input(_ pointer: UnsafeRawPointer, _ count: Int32) -> Data {
        Data(bytes: pointer, count: Int(count))
    }

    public static func output(_ data: Data) -> UnsafeMutableRawPointer {
        let result = UnsafeMutableRawPointer.allocate(byteCount: 4 + data.count, alignment: 8)
        result.storeBytes(of: UInt32(data.count).littleEndian, as: UInt32.self)
        data.withUnsafeBytes { bytes in
            if let base = bytes.baseAddress { (result + 4).copyMemory(from: base, byteCount: bytes.count) }
        }
        return result
    }
}
