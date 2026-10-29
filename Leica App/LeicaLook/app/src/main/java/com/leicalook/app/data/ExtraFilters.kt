package com.leicalook.app.data

import com.leicalook.app.model.Base
import com.leicalook.app.model.FilterItem
import com.leicalook.app.model.FilterParams
import com.leicalook.app.model.Groups

/** Filter bổ sung do app thiết kế (tham khảo phong cách Leica / Fujifilm / Kodak / Ricoh / phim điện ảnh / phim đen trắng). */
object ExtraFilters {
    private fun f(name: String, group: String, p: FilterParams) =
        FilterItem("x:" + name.lowercase().replace(Regex("[^a-z0-9]+"), "_"), name, group, p.sanitized(), true)

    val list: List<FilterItem> = listOf(
        // ---------------- Leica
        f("Leica Natural", "Leica", FilterParams(Base.NATURAL, tone = 8, warmth = 3, sharpness = 8, vignette = 8)),
        f("Leica Vivid", "Leica", FilterParams(Base.RICH, tone = 22, color = 45, highlights = -10, shadows = 8, sharpness = 12, vignette = 10)),
        f("Leica Vibrant", "Leica", FilterParams(Base.POSITIVE, tone = 25, color = 55, warmth = 5, highlights = -8, sharpness = 10, vignette = 12, coolBoost = 1)),
        f("Leica Contemporary", "Leica", FilterParams(Base.REFINED, tone = 18, color = -8, highlights = -12, shadows = -6, sharpness = 14, vignette = 10)),
        f("Leica Summicron", "Leica", FilterParams(Base.REFINED, tone = 12, color = 5, warmth = -4, sharpness = 20, vignette = 6)),
        f("Leica Summilux", "Leica", FilterParams(Base.REFINED, tone = 10, color = 12, warmth = 10, aura = 1, halo = 1, sharpness = 6, vignette = 22, warmBoost = 1)),
        f("Leica Rangefinder", "Leica", FilterParams(Base.TEXTURED, tone = 20, color = -12, warmth = 6, grain = 1, shadows = -10, highlights = -10, vignette = 18, sharpness = 6)),

        // ---------------- Fujifilm
        f("Provia", "Fujifilm", FilterParams(Base.POSITIVE, tone = 12, color = 12, sharpness = 5)),
        f("Velvia", "Fujifilm", FilterParams(Base.POSITIVE, tone = 35, color = 70, highlights = -10, shadows = -5, vignette = 10, coolBoost = 1)),
        f("Classic Chrome", "Fujifilm", FilterParams(Base.REFINED, tone = 30, color = -35, warmth = 5, highlights = -15, shadows = 10, fade = 8, grain = 1)),
        f("Classic Neg", "Fujifilm", FilterParams(Base.NEGATIVE, tone = 40, color = -10, warmth = 12, shadows = -15, grain = 1, splitAmount = 30, shadowHue = 190, highlightHue = 40, warmBoost = 1, coolBoost = 1)),
        f("Pro Neg Std", "Fujifilm", FilterParams(Base.NEGATIVE, tone = -20, color = -5, sharpness = -5)),
        f("Pro Neg Hi", "Fujifilm", FilterParams(Base.NEGATIVE, tone = 20, color = 5, sharpness = 5)),
        f("Eterna", "Fujifilm", FilterParams(Base.NEGATIVE, tone = -40, color = -30, fade = 15, highlights = -20, shadows = 20, splitAmount = 15, shadowHue = 200, highlightHue = 45)),
        f("Nostalgic Neg", "Fujifilm", FilterParams(Base.NEGATIVE, tone = 15, color = 15, warmth = 25, highlights = -20, shadows = -10, grain = 1, splitAmount = 25, shadowHue = 30, highlightHue = 50, warmBoost = 2)),
        f("Reala Ace", "Fujifilm", FilterParams(Base.REFINED, tone = 10, color = 8, tint = -6, highlights = -10, sharpness = 4)),

        // ---------------- Kodak
        f("Kodak Ektar 100", "Kodak", FilterParams(Base.POSITIVE, tone = 28, color = 60, warmth = 6, highlights = -12, sharpness = 12, grain = 1, warmBoost = 1)),
        f("Kodak Gold 200", "Kodak", FilterParams(Base.SUNLIT, tone = 12, color = 22, warmth = 38, grain = 1, highlights = -15, vignette = 12, warmBoost = 2)),
        f("Kodak Ultramax 400", "Kodak", FilterParams(Base.POSITIVE, tone = 18, color = 30, warmth = 22, grain = 2, vignette = 14, warmBoost = 1)),
        f("Kodak Portra 160", "Kodak", FilterParams(Base.NEGATIVE, tone = -25, color = 5, warmth = 12, highlights = -20, shadows = 12, grain = 1, sharpness = -6, warmBoost = 1)),
        f("Kodak Ektachrome 100", "Kodak", FilterParams(Base.POSITIVE, tone = 22, color = 28, warmth = -12, tint = -3, sharpness = 10, coolBoost = 1)),
        f("Kodak Vision3 500T", "Kodak", FilterParams(Base.NEGATIVE, tone = 5, color = 8, warmth = -30, grain = 2, aura = 1, halo = 1, splitAmount = 30, shadowHue = 205, highlightHue = 25, coolBoost = 1)),

        // ---------------- Ricoh
        f("Ricoh Positive Film", "Ricoh", FilterParams(Base.POSITIVE, tone = 35, color = 40, vignette = 10, sharpness = 15, coolBoost = 1)),
        f("Ricoh Negative Film", "Ricoh", FilterParams(Base.NEGATIVE, tone = -5, color = 8, warmth = 8, grain = 1, shadows = 10, vignette = 12)),
        f("Ricoh Cross Process", "Ricoh", FilterParams(Base.POSITIVE, tone = 30, color = 35, tint = 18, warmth = -8, splitAmount = 55, shadowHue = 170, highlightHue = 65, vignette = 15)),
        f("Ricoh Snap", "Ricoh", FilterParams(Base.REFINED, tone = 28, color = 6, sharpness = 25, shadows = -12, grain = 2, vignette = 10)),

        // ---------------- Cinematic
        f("Teal & Orange", "Cinematic", FilterParams(Base.NATURAL, tone = 25, color = 20, splitAmount = 60, shadowHue = 195, highlightHue = 28, warmBoost = 1, coolBoost = 1)),
        f("Blockbuster", "Cinematic", FilterParams(Base.REFINED, tone = 40, color = 15, splitAmount = 70, shadowHue = 200, highlightHue = 30, highlights = -15, shadows = -15, vignette = 25, sharpness = 12)),
        f("Bleach Bypass", "Cinematic", FilterParams(Base.TEXTURED, tone = 45, color = -45, grain = 2, sharpness = 20, highlights = -10, shadows = -10, vignette = 15)),
        f("Noir Night", "Cinematic", FilterParams(Base.NEGATIVE, exposure = -5, tone = 35, color = -10, warmth = -30, shadows = -20, vignette = 40, halo = 1, coolBoost = 2, splitAmount = 40, shadowHue = 225, highlightHue = 190)),
        f("Golden Hour", "Cinematic", FilterParams(Base.SUNLIT, exposure = 3, tone = 15, color = 25, warmth = 45, aura = 1, halo = 1, highlights = -10, warmBoost = 2, vignette = 12)),
        f("Matrix Green", "Cinematic", FilterParams(Base.NATURAL, tone = 30, color = -20, tint = -50, warmth = -15, splitAmount = 45, shadowHue = 130, highlightHue = 100, vignette = 20)),
        f("Soft Dream", "Cinematic", FilterParams(Base.REFINED, exposure = 3, tone = -10, color = 10, aura = 2, halo = 1, highlights = -15, fade = 10, sharpness = -15)),

        // ---------------- Vintage
        f("Fade Matte", "Vintage", FilterParams(Base.NEGATIVE, tone = -20, color = -15, fade = 35, highlights = -10, shadows = 15, grain = 1)),
        f("70s Warm", "Vintage", FilterParams(Base.SUNLIT, tone = -10, color = 10, warmth = 40, fade = 20, grain = 2, vignette = 30, warmBoost = 2, sharpness = -15)),
        f("Polaroid 600", "Vintage", FilterParams(Base.POSITIVE, tone = -15, color = -10, warmth = -8, tint = 10, fade = 22, grain = 1, vignette = 35, splitAmount = 25, shadowHue = 170, highlightHue = 55, sharpness = -20)),
        f("Cross Process", "Vintage", FilterParams(Base.POSITIVE, tone = 35, color = 45, tint = 22, splitAmount = 60, shadowHue = 165, highlightHue = 60, grain = 1, vignette = 18)),

        // ---------------- Portrait (chân dung)
        f("Soft Skin", "Portrait", FilterParams(Base.REFINED, exposure = 3, tone = -12, color = -5, warmth = 8, highlights = -15, shadows = 12, sharpness = -12, aura = 1, warmBoost = 1)),
        f("Warm Glow", "Portrait", FilterParams(Base.SUNLIT, tone = 5, color = 5, warmth = 18, highlights = -12, shadows = 10, aura = 1, warmBoost = 2, vignette = 10)),
        f("Clean Studio", "Portrait", FilterParams(Base.NATURAL, exposure = 2, tone = 15, color = -3, highlights = -10, shadows = 8, sharpness = 14)),
        f("Matte Portrait", "Portrait", FilterParams(Base.NEGATIVE, tone = -10, color = -12, fade = 18, warmth = 8, shadows = 10, grain = 1)),
        f("Golden Skin", "Portrait", FilterParams(Base.POSITIVE, tone = 14, color = 12, warmth = 25, highlights = -10, warmBoost = 2, vignette = 12)),
        f("Dark & Moody", "Portrait", FilterParams(Base.REFINED, exposure = -4, tone = 30, color = -15, warmth = 4, shadows = -20, highlights = -12, vignette = 35, splitAmount = 20, shadowHue = 200, highlightHue = 35)),
        f("Pastel Dream", "Portrait", FilterParams(Base.NATURAL, exposure = 4, tone = -25, color = -10, fade = 20, warmth = 6, tint = 6, highlights = -20, shadows = 15, aura = 1)),

        // ---------------- Food (đồ ăn)
        f("Tasty Warm", "Food", FilterParams(Base.POSITIVE, tone = 22, color = 38, warmth = 18, highlights = -10, shadows = 8, sharpness = 15, warmBoost = 2, vignette = 12)),
        f("Fresh & Bright", "Food", FilterParams(Base.RICH, exposure = 3, tone = 12, color = 30, warmth = -4, highlights = -12, shadows = 15, sharpness = 12, coolBoost = 1)),
        f("Rustic Dark", "Food", FilterParams(Base.TEXTURED, exposure = -3, tone = 28, color = 10, warmth = 14, shadows = -15, highlights = -10, vignette = 30, grain = 1, sharpness = 12)),
        f("Bakery", "Food", FilterParams(Base.SUNLIT, tone = 10, color = 20, warmth = 28, fade = 6, highlights = -12, aura = 1, warmBoost = 2)),
        f("Street Food", "Food", FilterParams(Base.POSITIVE, tone = 30, color = 45, warmth = 10, shadows = -8, sharpness = 20, vignette = 15)),
        f("Clean Menu", "Food", FilterParams(Base.NATURAL, exposure = 3, tone = 14, color = 15, highlights = -8, shadows = 10, sharpness = 18)),

        // ---------------- Travel (du lịch)
        f("Vivid Travel", "Travel", FilterParams(Base.RICH, tone = 20, color = 40, warmth = 4, highlights = -15, shadows = 12, sharpness = 14, coolBoost = 1)),
        f("Sunset Journey", "Travel", FilterParams(Base.SUNLIT, tone = 18, color = 30, warmth = 35, highlights = -15, shadows = 8, aura = 1, halo = 1, warmBoost = 2, vignette = 15, splitAmount = 25, shadowHue = 280, highlightHue = 30)),
        f("Tropical", "Travel", FilterParams(Base.RICH, tone = 15, color = 48, warmth = -6, tint = -4, highlights = -10, shadows = 10, coolBoost = 2, sharpness = 10)),
        f("City Nights", "Travel", FilterParams(Base.NEGATIVE, exposure = -3, tone = 28, color = 10, warmth = -12, shadows = -10, halo = 1, coolBoost = 1, splitAmount = 35, shadowHue = 215, highlightHue = 30, vignette = 25, grain = 1)),
        f("Old Town", "Travel", FilterParams(Base.TEXTURED, tone = 18, color = -10, warmth = 15, fade = 10, grain = 1, vignette = 25, sharpness = 10, shadows = -8)),
        f("Postcard", "Travel", FilterParams(Base.POSITIVE, tone = 15, color = 28, warmth = 10, highlights = -12, aura = 1, fade = 5, vignette = 10)),

        // ---------------- Indoor (trong nhà)
        f("Bright Home", "Indoor", FilterParams(Base.NATURAL, exposure = 5, tone = 5, color = 10, warmth = -3, highlights = -15, shadows = 22, sharpness = 8)),
        f("Warm Cafe", "Indoor", FilterParams(Base.SUNLIT, exposure = 2, tone = 8, color = 10, warmth = 24, shadows = 10, highlights = -12, aura = 1, warmBoost = 1, vignette = 18)),
        f("Cozy Evening", "Indoor", FilterParams(Base.NEGATIVE, exposure = -2, tone = 12, color = 5, warmth = 30, shadows = 8, aura = 1, halo = 1, warmBoost = 2, vignette = 25, grain = 1)),
        f("Tungsten Fix", "Indoor", FilterParams(Base.NATURAL, exposure = 3, tone = 8, warmth = -22, highlights = -10, shadows = 15, sharpness = 6)),
        f("Low Light Boost", "Indoor", FilterParams(Base.REFINED, exposure = 8, tone = 8, color = 5, highlights = -20, shadows = 30, sharpness = 10)),
        f("Minimal White", "Indoor", FilterParams(Base.NATURAL, exposure = 6, tone = -5, color = -8, warmth = -2, fade = 12, highlights = -18, shadows = 20)),

        // ---------------- Outdoor (ngoài trời)
        f("Clear Sky", "Outdoor", FilterParams(Base.RICH, tone = 18, color = 32, warmth = -5, highlights = -18, shadows = 14, coolBoost = 2, sharpness = 14)),
        f("Green Nature", "Outdoor", FilterParams(Base.POSITIVE, tone = 16, color = 35, tint = -8, warmth = 6, highlights = -12, shadows = 12, sharpness = 12)),
        f("Sunny Day", "Outdoor", FilterParams(Base.SUNLIT, tone = 14, color = 22, warmth = 14, highlights = -14, shadows = 12, sharpness = 10)),
        f("Overcast Fix", "Outdoor", FilterParams(Base.REFINED, exposure = 4, tone = 25, color = 25, warmth = 6, highlights = -5, shadows = 10, sharpness = 12)),
        f("Misty Morning", "Outdoor", FilterParams(Base.NEGATIVE, exposure = 3, tone = -25, color = -12, warmth = -6, fade = 18, highlights = -20, aura = 2, halo = 1, sharpness = -8)),
        f("Beach", "Outdoor", FilterParams(Base.RICH, exposure = 2, tone = 12, color = 38, tint = -3, highlights = -15, shadows = 10, warmBoost = 1, coolBoost = 2, sharpness = 10)),
        f("Mountain Drama", "Outdoor", FilterParams(Base.TEXTURED, tone = 42, color = 10, warmth = -8, highlights = -25, shadows = 10, sharpness = 22, vignette = 20, coolBoost = 1)),

        // ---------------- Đen trắng
        f("Leica Monochrome", Groups.BW, FilterParams(Base.BW, tone = 30, grain = 1, highlights = -10, shadows = -15, vignette = 15, sharpness = 12)),
        f("Leica Sepia", Groups.BW, FilterParams(Base.BW, tone = 15, sepia = 75, fade = 8, grain = 1, vignette = 22, sharpness = 4)),
        f("Tri-X 400", Groups.BW, FilterParams(Base.BW, tone = 40, grain = 3, highlights = -10, shadows = -10, vignette = 18, sharpness = 8)),
        f("Ilford HP5", Groups.BW, FilterParams(Base.BW, tone = 22, grain = 2, shadows = 5, highlights = -12, sharpness = 4)),
        f("Acros", Groups.BW, FilterParams(Base.BW, tone = 30, grain = 1, shadows = -18, highlights = -8, bwFilter = 1, sharpness = 15)),
        f("High Contrast B&W", Groups.BW, FilterParams(Base.BW, tone = 72, grain = 2, shadows = -30, highlights = 18, vignette = 20, sharpness = 15)),
        f("B&W Yellow Filter", Groups.BW, FilterParams(Base.BW, tone = 25, grain = 1, bwFilter = 1)),
        f("B&W Orange Filter", Groups.BW, FilterParams(Base.BW, tone = 30, grain = 1, bwFilter = 2)),
        f("B&W Red Filter", Groups.BW, FilterParams(Base.BW, tone = 38, grain = 1, bwFilter = 3, vignette = 12)),
        f("B&W Green Filter", Groups.BW, FilterParams(Base.BW, tone = 22, grain = 1, bwFilter = 4)),
        f("B&W Blue Filter", Groups.BW, FilterParams(Base.BW, tone = 22, grain = 1, bwFilter = 5)),
        f("B&W Soft Film", Groups.BW, FilterParams(Base.BW, tone = -15, fade = 25, grain = 2, aura = 1, shadows = 10, sharpness = -10)),
        f("Selenium Tone", Groups.BW, FilterParams(Base.BW, tone = 28, grain = 1, sepia = 25, splitAmount = 35, shadowHue = 280, highlightHue = 40)),
    )
}
