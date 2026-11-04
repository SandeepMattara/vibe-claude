import Foundation

/// Filter bổ sung do app thiết kế (tham khảo phong cách Leica / Fujifilm / Kodak / Ricoh / phim điện ảnh / phim đen trắng).
enum ExtraFilters {
    private static func f(_ name: String, _ group: String, _ base: Int, _ set: (inout FilterParams) -> Void) -> FilterItem {
        var p = FilterParams(); p.base = base; set(&p)
        let id = "x:" + name.lowercased().replacingOccurrences(of: "[^a-z0-9]+", with: "_", options: .regularExpression)
        return FilterItem(id: id, name: name, group: group, params: p.sanitized(), builtin: true)
    }

    static let list: [FilterItem] = [
        // ---------------- Leica
        f("Leica Natural", "Leica", Base.natural) { $0.tone = 8; $0.warmth = 3; $0.sharpness = 8; $0.vignette = 8 },
        f("Leica Vivid", "Leica", Base.rich) { $0.tone = 22; $0.color = 45; $0.highlights = -10; $0.shadows = 8; $0.sharpness = 12; $0.vignette = 10 },
        f("Leica Vibrant", "Leica", Base.positive) { $0.tone = 25; $0.color = 55; $0.warmth = 5; $0.highlights = -8; $0.sharpness = 10; $0.vignette = 12; $0.coolBoost = 1 },
        f("Leica Contemporary", "Leica", Base.refined) { $0.tone = 18; $0.color = -8; $0.highlights = -12; $0.shadows = -6; $0.sharpness = 14; $0.vignette = 10 },
        f("Leica Summicron", "Leica", Base.refined) { $0.tone = 12; $0.color = 5; $0.warmth = -4; $0.sharpness = 20; $0.vignette = 6 },
        f("Leica Summilux", "Leica", Base.refined) { $0.tone = 10; $0.color = 12; $0.warmth = 10; $0.aura = 1; $0.halo = 1; $0.sharpness = 6; $0.vignette = 22; $0.warmBoost = 1 },
        f("Leica Rangefinder", "Leica", Base.textured) { $0.tone = 20; $0.color = -12; $0.warmth = 6; $0.grain = 1; $0.shadows = -10; $0.highlights = -10; $0.vignette = 18; $0.sharpness = 6 },
        // ---------------- Fujifilm
        f("Provia", "Fujifilm", Base.positive) { $0.tone = 12; $0.color = 12; $0.sharpness = 5 },
        f("Velvia", "Fujifilm", Base.positive) { $0.tone = 35; $0.color = 70; $0.highlights = -10; $0.shadows = -5; $0.vignette = 10; $0.coolBoost = 1 },
        f("Classic Chrome", "Fujifilm", Base.refined) { $0.tone = 30; $0.color = -35; $0.warmth = 5; $0.highlights = -15; $0.shadows = 10; $0.fade = 8; $0.grain = 1 },
        f("Classic Neg", "Fujifilm", Base.negative) { $0.tone = 40; $0.color = -10; $0.warmth = 12; $0.shadows = -15; $0.grain = 1; $0.splitAmount = 30; $0.shadowHue = 190; $0.highlightHue = 40; $0.warmBoost = 1; $0.coolBoost = 1 },
        f("Pro Neg Std", "Fujifilm", Base.negative) { $0.tone = -20; $0.color = -5; $0.sharpness = -5 },
        f("Pro Neg Hi", "Fujifilm", Base.negative) { $0.tone = 20; $0.color = 5; $0.sharpness = 5 },
        f("Eterna", "Fujifilm", Base.negative) { $0.tone = -40; $0.color = -30; $0.fade = 15; $0.highlights = -20; $0.shadows = 20; $0.splitAmount = 15; $0.shadowHue = 200; $0.highlightHue = 45 },
        f("Nostalgic Neg", "Fujifilm", Base.negative) { $0.tone = 15; $0.color = 15; $0.warmth = 25; $0.highlights = -20; $0.shadows = -10; $0.grain = 1; $0.splitAmount = 25; $0.shadowHue = 30; $0.highlightHue = 50; $0.warmBoost = 2 },
        f("Reala Ace", "Fujifilm", Base.refined) { $0.tone = 10; $0.color = 8; $0.tint = -6; $0.highlights = -10; $0.sharpness = 4 },
        // ---------------- Kodak
        f("Kodak Ektar 100", "Kodak", Base.positive) { $0.tone = 28; $0.color = 60; $0.warmth = 6; $0.highlights = -12; $0.sharpness = 12; $0.grain = 1; $0.warmBoost = 1 },
        f("Kodak Gold 200", "Kodak", Base.sunlit) { $0.tone = 12; $0.color = 22; $0.warmth = 38; $0.grain = 1; $0.highlights = -15; $0.vignette = 12; $0.warmBoost = 2 },
        f("Kodak Ultramax 400", "Kodak", Base.positive) { $0.tone = 18; $0.color = 30; $0.warmth = 22; $0.grain = 2; $0.vignette = 14; $0.warmBoost = 1 },
        f("Kodak Portra 160", "Kodak", Base.negative) { $0.tone = -25; $0.color = 5; $0.warmth = 12; $0.highlights = -20; $0.shadows = 12; $0.grain = 1; $0.sharpness = -6; $0.warmBoost = 1 },
        f("Kodak Ektachrome 100", "Kodak", Base.positive) { $0.tone = 22; $0.color = 28; $0.warmth = -12; $0.tint = -3; $0.sharpness = 10; $0.coolBoost = 1 },
        f("Kodak Vision3 500T", "Kodak", Base.negative) { $0.tone = 5; $0.color = 8; $0.warmth = -30; $0.grain = 2; $0.aura = 1; $0.halo = 1; $0.splitAmount = 30; $0.shadowHue = 205; $0.highlightHue = 25; $0.coolBoost = 1 },
        // ---------------- Ricoh
        f("Ricoh Positive Film", "Ricoh", Base.positive) { $0.tone = 35; $0.color = 40; $0.vignette = 10; $0.sharpness = 15; $0.coolBoost = 1 },
        f("Ricoh Negative Film", "Ricoh", Base.negative) { $0.tone = -5; $0.color = 8; $0.warmth = 8; $0.grain = 1; $0.shadows = 10; $0.vignette = 12 },
        f("Ricoh Cross Process", "Ricoh", Base.positive) { $0.tone = 30; $0.color = 35; $0.tint = 18; $0.warmth = -8; $0.splitAmount = 55; $0.shadowHue = 170; $0.highlightHue = 65; $0.vignette = 15 },
        f("Ricoh Snap", "Ricoh", Base.refined) { $0.tone = 28; $0.color = 6; $0.sharpness = 25; $0.shadows = -12; $0.grain = 2; $0.vignette = 10 },
        // ---------------- Cinematic
        f("Teal & Orange", "Cinematic", Base.natural) { $0.tone = 25; $0.color = 20; $0.splitAmount = 60; $0.shadowHue = 195; $0.highlightHue = 28; $0.warmBoost = 1; $0.coolBoost = 1 },
        f("Blockbuster", "Cinematic", Base.refined) { $0.tone = 40; $0.color = 15; $0.splitAmount = 70; $0.shadowHue = 200; $0.highlightHue = 30; $0.highlights = -15; $0.shadows = -15; $0.vignette = 25; $0.sharpness = 12 },
        f("Bleach Bypass", "Cinematic", Base.textured) { $0.tone = 45; $0.color = -45; $0.grain = 2; $0.sharpness = 20; $0.highlights = -10; $0.shadows = -10; $0.vignette = 15 },
        f("Noir Night", "Cinematic", Base.negative) { $0.exposure = -5; $0.tone = 35; $0.color = -10; $0.warmth = -30; $0.shadows = -20; $0.vignette = 40; $0.halo = 1; $0.coolBoost = 2; $0.splitAmount = 40; $0.shadowHue = 225; $0.highlightHue = 190 },
        f("Golden Hour", "Cinematic", Base.sunlit) { $0.exposure = 3; $0.tone = 15; $0.color = 25; $0.warmth = 45; $0.aura = 1; $0.halo = 1; $0.highlights = -10; $0.warmBoost = 2; $0.vignette = 12 },
        f("Matrix Green", "Cinematic", Base.natural) { $0.tone = 30; $0.color = -20; $0.tint = -50; $0.warmth = -15; $0.splitAmount = 45; $0.shadowHue = 130; $0.highlightHue = 100; $0.vignette = 20 },
        f("Soft Dream", "Cinematic", Base.refined) { $0.exposure = 3; $0.tone = -10; $0.color = 10; $0.aura = 2; $0.halo = 1; $0.highlights = -15; $0.fade = 10; $0.sharpness = -15 },
        // ---------------- Vintage
        f("Fade Matte", "Vintage", Base.negative) { $0.tone = -20; $0.color = -15; $0.fade = 35; $0.highlights = -10; $0.shadows = 15; $0.grain = 1 },
        f("70s Warm", "Vintage", Base.sunlit) { $0.tone = -10; $0.color = 10; $0.warmth = 40; $0.fade = 20; $0.grain = 2; $0.vignette = 30; $0.warmBoost = 2; $0.sharpness = -15 },
        f("Polaroid 600", "Vintage", Base.positive) { $0.tone = -15; $0.color = -10; $0.warmth = -8; $0.tint = 10; $0.fade = 22; $0.grain = 1; $0.vignette = 35; $0.splitAmount = 25; $0.shadowHue = 170; $0.highlightHue = 55; $0.sharpness = -20 },
        f("Cross Process", "Vintage", Base.positive) { $0.tone = 35; $0.color = 45; $0.tint = 22; $0.splitAmount = 60; $0.shadowHue = 165; $0.highlightHue = 60; $0.grain = 1; $0.vignette = 18 },
        // ---------------- Portrait (chân dung)
        f("Soft Skin", "Portrait", Base.refined) { $0.exposure = 3; $0.tone = -12; $0.color = -5; $0.warmth = 8; $0.highlights = -15; $0.shadows = 12; $0.sharpness = -12; $0.aura = 1; $0.warmBoost = 1 },
        f("Warm Glow", "Portrait", Base.sunlit) { $0.tone = 5; $0.color = 5; $0.warmth = 18; $0.highlights = -12; $0.shadows = 10; $0.aura = 1; $0.warmBoost = 2; $0.vignette = 10 },
        f("Clean Studio", "Portrait", Base.natural) { $0.exposure = 2; $0.tone = 15; $0.color = -3; $0.highlights = -10; $0.shadows = 8; $0.sharpness = 14 },
        f("Matte Portrait", "Portrait", Base.negative) { $0.tone = -10; $0.color = -12; $0.fade = 18; $0.warmth = 8; $0.shadows = 10; $0.grain = 1 },
        f("Golden Skin", "Portrait", Base.positive) { $0.tone = 14; $0.color = 12; $0.warmth = 25; $0.highlights = -10; $0.warmBoost = 2; $0.vignette = 12 },
        f("Dark & Moody", "Portrait", Base.refined) { $0.exposure = -4; $0.tone = 30; $0.color = -15; $0.warmth = 4; $0.shadows = -20; $0.highlights = -12; $0.vignette = 35; $0.splitAmount = 20; $0.shadowHue = 200; $0.highlightHue = 35 },
        f("Pastel Dream", "Portrait", Base.natural) { $0.exposure = 4; $0.tone = -25; $0.color = -10; $0.fade = 20; $0.warmth = 6; $0.tint = 6; $0.highlights = -20; $0.shadows = 15; $0.aura = 1 },
        // ---------------- Food (đồ ăn)
        f("Tasty Warm", "Food", Base.positive) { $0.tone = 22; $0.color = 38; $0.warmth = 18; $0.highlights = -10; $0.shadows = 8; $0.sharpness = 15; $0.warmBoost = 2; $0.vignette = 12 },
        f("Fresh & Bright", "Food", Base.rich) { $0.exposure = 3; $0.tone = 12; $0.color = 30; $0.warmth = -4; $0.highlights = -12; $0.shadows = 15; $0.sharpness = 12; $0.coolBoost = 1 },
        f("Rustic Dark", "Food", Base.textured) { $0.exposure = -3; $0.tone = 28; $0.color = 10; $0.warmth = 14; $0.shadows = -15; $0.highlights = -10; $0.vignette = 30; $0.grain = 1; $0.sharpness = 12 },
        f("Bakery", "Food", Base.sunlit) { $0.tone = 10; $0.color = 20; $0.warmth = 28; $0.fade = 6; $0.highlights = -12; $0.aura = 1; $0.warmBoost = 2 },
        f("Street Food", "Food", Base.positive) { $0.tone = 30; $0.color = 45; $0.warmth = 10; $0.shadows = -8; $0.sharpness = 20; $0.vignette = 15 },
        f("Clean Menu", "Food", Base.natural) { $0.exposure = 3; $0.tone = 14; $0.color = 15; $0.highlights = -8; $0.shadows = 10; $0.sharpness = 18 },
        // ---------------- Travel (du lịch)
        f("Vivid Travel", "Travel", Base.rich) { $0.tone = 20; $0.color = 40; $0.warmth = 4; $0.highlights = -15; $0.shadows = 12; $0.sharpness = 14; $0.coolBoost = 1 },
        f("Sunset Journey", "Travel", Base.sunlit) { $0.tone = 18; $0.color = 30; $0.warmth = 35; $0.highlights = -15; $0.shadows = 8; $0.aura = 1; $0.halo = 1; $0.warmBoost = 2; $0.vignette = 15; $0.splitAmount = 25; $0.shadowHue = 280; $0.highlightHue = 30 },
        f("Tropical", "Travel", Base.rich) { $0.tone = 15; $0.color = 48; $0.warmth = -6; $0.tint = -4; $0.highlights = -10; $0.shadows = 10; $0.coolBoost = 2; $0.sharpness = 10 },
        f("City Nights", "Travel", Base.negative) { $0.exposure = -3; $0.tone = 28; $0.color = 10; $0.warmth = -12; $0.shadows = -10; $0.halo = 1; $0.coolBoost = 1; $0.splitAmount = 35; $0.shadowHue = 215; $0.highlightHue = 30; $0.vignette = 25; $0.grain = 1 },
        f("Old Town", "Travel", Base.textured) { $0.tone = 18; $0.color = -10; $0.warmth = 15; $0.fade = 10; $0.grain = 1; $0.vignette = 25; $0.sharpness = 10; $0.shadows = -8 },
        f("Postcard", "Travel", Base.positive) { $0.tone = 15; $0.color = 28; $0.warmth = 10; $0.highlights = -12; $0.aura = 1; $0.fade = 5; $0.vignette = 10 },
        // ---------------- Indoor (trong nhà)
        f("Bright Home", "Indoor", Base.natural) { $0.exposure = 5; $0.tone = 5; $0.color = 10; $0.warmth = -3; $0.highlights = -15; $0.shadows = 22; $0.sharpness = 8 },
        f("Warm Cafe", "Indoor", Base.sunlit) { $0.exposure = 2; $0.tone = 8; $0.color = 10; $0.warmth = 24; $0.shadows = 10; $0.highlights = -12; $0.aura = 1; $0.warmBoost = 1; $0.vignette = 18 },
        f("Cozy Evening", "Indoor", Base.negative) { $0.exposure = -2; $0.tone = 12; $0.color = 5; $0.warmth = 30; $0.shadows = 8; $0.aura = 1; $0.halo = 1; $0.warmBoost = 2; $0.vignette = 25; $0.grain = 1 },
        f("Tungsten Fix", "Indoor", Base.natural) { $0.exposure = 3; $0.tone = 8; $0.warmth = -22; $0.highlights = -10; $0.shadows = 15; $0.sharpness = 6 },
        f("Low Light Boost", "Indoor", Base.refined) { $0.exposure = 8; $0.tone = 8; $0.color = 5; $0.highlights = -20; $0.shadows = 30; $0.sharpness = 10 },
        f("Minimal White", "Indoor", Base.natural) { $0.exposure = 6; $0.tone = -5; $0.color = -8; $0.warmth = -2; $0.fade = 12; $0.highlights = -18; $0.shadows = 20 },
        // ---------------- Outdoor (ngoài trời)
        f("Clear Sky", "Outdoor", Base.rich) { $0.tone = 18; $0.color = 32; $0.warmth = -5; $0.highlights = -18; $0.shadows = 14; $0.coolBoost = 2; $0.sharpness = 14 },
        f("Green Nature", "Outdoor", Base.positive) { $0.tone = 16; $0.color = 35; $0.tint = -8; $0.warmth = 6; $0.highlights = -12; $0.shadows = 12; $0.sharpness = 12 },
        f("Sunny Day", "Outdoor", Base.sunlit) { $0.tone = 14; $0.color = 22; $0.warmth = 14; $0.highlights = -14; $0.shadows = 12; $0.sharpness = 10 },
        f("Overcast Fix", "Outdoor", Base.refined) { $0.exposure = 4; $0.tone = 25; $0.color = 25; $0.warmth = 6; $0.highlights = -5; $0.shadows = 10; $0.sharpness = 12 },
        f("Misty Morning", "Outdoor", Base.negative) { $0.exposure = 3; $0.tone = -25; $0.color = -12; $0.warmth = -6; $0.fade = 18; $0.highlights = -20; $0.aura = 2; $0.halo = 1; $0.sharpness = -8 },
        f("Beach", "Outdoor", Base.rich) { $0.exposure = 2; $0.tone = 12; $0.color = 38; $0.tint = -3; $0.highlights = -15; $0.shadows = 10; $0.warmBoost = 1; $0.coolBoost = 2; $0.sharpness = 10 },
        f("Mountain Drama", "Outdoor", Base.textured) { $0.tone = 42; $0.color = 10; $0.warmth = -8; $0.highlights = -25; $0.shadows = 10; $0.sharpness = 22; $0.vignette = 20; $0.coolBoost = 1 },
        // ---------------- Đen trắng
        f("Leica Monochrome", Groups.bw, Base.bw) { $0.tone = 30; $0.grain = 1; $0.highlights = -10; $0.shadows = -15; $0.vignette = 15; $0.sharpness = 12 },
        f("Leica Sepia", Groups.bw, Base.bw) { $0.tone = 15; $0.sepia = 75; $0.fade = 8; $0.grain = 1; $0.vignette = 22; $0.sharpness = 4 },
        f("Tri-X 400", Groups.bw, Base.bw) { $0.tone = 40; $0.grain = 3; $0.highlights = -10; $0.shadows = -10; $0.vignette = 18; $0.sharpness = 8 },
        f("Ilford HP5", Groups.bw, Base.bw) { $0.tone = 22; $0.grain = 2; $0.shadows = 5; $0.highlights = -12; $0.sharpness = 4 },
        f("Acros", Groups.bw, Base.bw) { $0.tone = 30; $0.grain = 1; $0.shadows = -18; $0.highlights = -8; $0.bwFilter = 1; $0.sharpness = 15 },
        f("High Contrast B&W", Groups.bw, Base.bw) { $0.tone = 72; $0.grain = 2; $0.shadows = -30; $0.highlights = 18; $0.vignette = 20; $0.sharpness = 15 },
        f("B&W Yellow Filter", Groups.bw, Base.bw) { $0.tone = 25; $0.grain = 1; $0.bwFilter = 1 },
        f("B&W Orange Filter", Groups.bw, Base.bw) { $0.tone = 30; $0.grain = 1; $0.bwFilter = 2 },
        f("B&W Red Filter", Groups.bw, Base.bw) { $0.tone = 38; $0.grain = 1; $0.bwFilter = 3; $0.vignette = 12 },
        f("B&W Green Filter", Groups.bw, Base.bw) { $0.tone = 22; $0.grain = 1; $0.bwFilter = 4 },
        f("B&W Blue Filter", Groups.bw, Base.bw) { $0.tone = 22; $0.grain = 1; $0.bwFilter = 5 },
        f("B&W Soft Film", Groups.bw, Base.bw) { $0.tone = -15; $0.fade = 25; $0.grain = 2; $0.aura = 1; $0.shadows = 10; $0.sharpness = -10 },
        f("Selenium Tone", Groups.bw, Base.bw) { $0.tone = 28; $0.grain = 1; $0.sepia = 25; $0.splitAmount = 35; $0.shadowHue = 280; $0.highlightHue = 40 },
    ]
}
