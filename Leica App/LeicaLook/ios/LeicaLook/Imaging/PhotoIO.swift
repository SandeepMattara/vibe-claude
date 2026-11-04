import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Photos
import UIKit

enum ExifMode: String, CaseIterable, Identifiable {
    case keep, noGps, none
    var id: String { rawValue }
    var label: String {
        switch self { case .keep: return L("Giữ nguyên EXIF (kể cả GPS)"); case .noGps: return L("Xoá vị trí GPS"); case .none: return L("Xoá toàn bộ EXIF") }
    }
}

enum DateMode: String, CaseIterable, Identifiable {
    case saveTime, original
    var id: String { rawValue }
    var label: String { L(self == .saveTime ? "Ngày giờ lúc lưu (ảnh mới hiện ở đầu Thư viện)" : "Giữ ngày chụp gốc (ảnh nằm cạnh ảnh gốc)") }
}

enum OutFormat: String, CaseIterable, Identifiable {
    case jpeg98, jpeg100, heic, png
    var id: String { rawValue }
    var label: String {
        switch self {
        case .jpeg98: return L("JPEG chất lượng 98")
        case .jpeg100: return L("JPEG chất lượng 100 (tối đa)")
        case .heic: return L("HEIC chất lượng cao (nhỏ hơn JPEG)")
        case .png: return L("PNG không nén mất dữ liệu")
        }
    }
    var ext: String { switch self { case .png: return "png"; case .heic: return "heic"; default: return "jpg" } }
    var type: UTType { switch self { case .png: return .png; case .heic: return .heic; default: return .jpeg } }
    var quality: Double { switch self { case .jpeg98: return 0.98; case .jpeg100: return 1.0; case .heic: return 0.95; case .png: return 1.0 } }
}

/// Ảnh dưới dạng điểm ảnh ARGB (0xAARRGGBB) — định dạng engine xử lý.
struct PixelImage {
    let w: Int, h: Int
    var px: [UInt32]
}

struct SavedPhoto { let name: String; let width: Int; let height: Int; let bytes: Int }

enum PhotoError: LocalizedError {
    case decode, encode, denied, save(String)
    var errorDescription: String? {
        switch self {
        case .decode: return L("Không đọc được ảnh")
        case .encode: return L("Nén ảnh thất bại")
        case .denied: return L("Chưa được cấp quyền lưu vào Thư viện ảnh. Vào Cài đặt → Leica Look → Ảnh để cho phép.")
        case .save(let m): return L("Không lưu được ảnh: \(m)")
        }
    }
}

enum PhotoIO {
    static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
    static let bitmapInfo = CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    /// Giải mã ảnh về cạnh dài <= maxSide (0 = nguyên kích thước), đã xoay đúng chiều EXIF.
    static func decode(_ data: Data, maxSide: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        var side = maxSide
        if side <= 0 {
            let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
            let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0, h = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0
            side = max(w, h, 1)
        }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    /// Vẽ CGImage (sRGB) vào bộ đệm ARGB mới; trả bộ đệm + context để dùng tiếp (xử lý tại chỗ).
    static func makeContext(_ cg: CGImage, buffer: UnsafeMutablePointer<UInt32>) -> CGContext? {
        let w = cg.width, h = cg.height
        guard let ctx = CGContext(data: buffer, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: srgb, bitmapInfo: bitmapInfo) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // noneSkipFirst bỏ qua alpha: ghi 0xFF để engine giữ nguyên
        for i in 0..<(w * h) { buffer[i] |= 0xFF00_0000 }
        return ctx
    }

    static func pixels(_ cg: CGImage) -> PixelImage? {
        let w = cg.width, h = cg.height
        let buf = Buf<UInt32>(w * h, zero: 0)
        return withExtendedLifetime(buf) { () -> PixelImage? in
            guard makeContext(cg, buffer: buf.p) != nil else { return nil }
            return PixelImage(w: w, h: h, px: Array(UnsafeBufferPointer(start: buf.p, count: w * h)))
        }
    }

    /// Tạo CGImage SỞ HỮU dữ liệu riêng (không tham chiếu vào mảng gốc), nên an toàn dù mảng bị giải phóng sau đó.
    static func cgImage(_ px: [UInt32], _ w: Int, _ h: Int) -> CGImage? {
        let data = px.withUnsafeBytes { Data($0) } as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: srgb,
                       bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// Thu nhỏ một PixelImage (dùng cho thumbnail).
    static func scaled(_ img: CGImage, maxSide: Int) -> PixelImage? {
        let s = min(1, Double(maxSide) / Double(max(img.width, img.height)))
        let w = max(1, Int((Double(img.width) * s).rounded())), h = max(1, Int((Double(img.height) * s).rounded()))
        let buf = Buf<UInt32>(w * h, zero: 0)
        return withExtendedLifetime(buf) { () -> PixelImage? in
            guard let ctx = CGContext(data: buf.p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: srgb, bitmapInfo: bitmapInfo) else { return nil }
            ctx.interpolationQuality = .high
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            for i in 0..<(w * h) { buf.p[i] |= 0xFF00_0000 }
            return PixelImage(w: w, h: h, px: Array(UnsafeBufferPointer(start: buf.p, count: w * h)))
        }
    }

    // ------------------------------------------------------------------ lưu ảnh

    private static func metadata(from data: Data, exif: ExifMode, date: DateMode) -> [CFString: Any] {
        var out: [CFString: Any] = [:]
        if exif != .none, let src = CGImageSourceCreateWithData(data as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            if let e = props[kCGImagePropertyExifDictionary] { out[kCGImagePropertyExifDictionary] = e }
            if let t = props[kCGImagePropertyTIFFDictionary] { out[kCGImagePropertyTIFFDictionary] = t }
            if exif == .keep, let g = props[kCGImagePropertyGPSDictionary] { out[kCGImagePropertyGPSDictionary] = g }
        }
        // ảnh đã được xoay đúng chiều khi giải mã nên KHÔNG ghi lại Orientation
        out[kCGImagePropertyOrientation] = 1
        if var tiff = out[kCGImagePropertyTIFFDictionary] as? [CFString: Any] { tiff[kCGImagePropertyTIFFOrientation] = 1; out[kCGImagePropertyTIFFDictionary] = tiff }
        let hasOriginal = ((out[kCGImagePropertyExifDictionary] as? [CFString: Any])?[kCGImagePropertyExifDateTimeOriginal]) != nil
        if !(date == .original && hasOriginal) {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy:MM:dd HH:mm:ss"
            let ts = f.string(from: Date())
            var e = (out[kCGImagePropertyExifDictionary] as? [CFString: Any]) ?? [:]
            e[kCGImagePropertyExifDateTimeOriginal] = ts; e[kCGImagePropertyExifDateTimeDigitized] = ts
            out[kCGImagePropertyExifDictionary] = e
            var t = (out[kCGImagePropertyTIFFDictionary] as? [CFString: Any]) ?? [:]
            t[kCGImagePropertyTIFFDateTime] = ts
            out[kCGImagePropertyTIFFDictionary] = t
        }
        return out
    }

    private static func originalDate(_ data: Data) -> Date? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let s = (props[kCGImagePropertyExifDictionary] as? [CFString: Any])?[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: s)
    }

    /// Áp filter lên ẢNH GỐC ở độ phân giải đầy đủ (theo dải, không resize) rồi lưu vào Thư viện ảnh.
    static func renderAndSave(
        data: Data, params: FilterParams, intensity: Float, name: String,
        format: OutFormat, exif: ExifMode, date: DateMode, progress: @escaping (Float) -> Void
    ) async throws -> SavedPhoto {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw PhotoError.denied }

        let file: (URL, Int, Int) = try await Task.detached(priority: .userInitiated) {
            guard let cg = decode(data, maxSide: 0) else { throw PhotoError.decode }
            let w = cg.width, h = cg.height
            let buf = Buf<UInt32>(w * h, zero: 0)
            defer { withExtendedLifetime(buf) {} }            // bộ đệm phải sống đến khi ctx.makeImage() xong
            guard let ctx = makeContext(cg, buffer: buf.p) else { throw PhotoError.decode }
            progress(0.05)
            FilterEngine(params).applyInPlace(buf.p, w, h, intensity) { progress(0.05 + $0 * 0.85) }
            guard let out = ctx.makeImage() else { throw PhotoError.encode }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).\(format.ext)")
            try? FileManager.default.removeItem(at: url)
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, format.type.identifier as CFString, 1, nil) else { throw PhotoError.encode }
            var props = metadata(from: data, exif: exif, date: date)
            if format != .png { props[kCGImageDestinationLossyCompressionQuality] = format.quality }
            CGImageDestinationAddImage(dest, out, props as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw PhotoError.encode }
            progress(0.95)
            return (url, w, h)
        }.value

        let created = date == .original ? (originalDate(data) ?? Date()) : Date()
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let req = PHAssetCreationRequest.forAsset()
                let opts = PHAssetResourceCreationOptions(); opts.shouldMoveFile = true
                req.addResource(with: .photo, fileURL: file.0, options: opts)
                req.creationDate = created
            }
        } catch { throw PhotoError.save(error.localizedDescription) }
        let bytes = (try? FileManager.default.attributesOfItem(atPath: file.0.path)[.size] as? Int) ?? 0
        progress(1)
        return SavedPhoto(name: name, width: file.1, height: file.2, bytes: bytes)
    }
}
