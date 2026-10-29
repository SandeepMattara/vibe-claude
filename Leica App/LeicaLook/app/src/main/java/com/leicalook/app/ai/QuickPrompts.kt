package com.leicalook.app.ai

/** Prompt nhanh cho Gemini: "tên hiển thị" → prompt đầy đủ. Mọi prompt đều nhắc giữ khuôn mặt, bố cục, tỉ lệ và độ phân giải để ảnh không giảm chất lượng. */
object QuickPrompts {
    val all: LinkedHashMap<String, String> = linkedMapOf(
        "Sống động" to "Làm cho ảnh đính kèm sống động hơn: màu sắc tươi và đậm hơn vừa phải, ánh sáng và độ tương phản cân bằng, chi tiết rõ nét, trông tự nhiên. Giữ nguyên khuôn mặt, bố cục, tỉ lệ khung hình và độ phân giải; không thêm hay bớt vật thể.",
        "Cartoon" to "Biến ảnh đính kèm thành ảnh phong cách cartoon hiện đại: nét viền rõ, màu phẳng tươi sáng, đổ bóng đơn giản. Giữ nguyên khuôn mặt, bố cục, tỉ lệ khung hình; ảnh sắc nét, độ phân giải cao, không mờ.",
        "Hoạt hình 2D" to "Chuyển ảnh đính kèm thành khung hình phim hoạt hình 2D vẽ tay: nét sạch, màu mượt, ánh sáng dịu. Giữ nguyên nhân vật, bố cục và biểu cảm; chi tiết sắc nét, không thêm chữ hay logo.",
        "Anime" to "Vẽ lại ảnh đính kèm theo phong cách anime Nhật Bản: mắt to sáng, tóc có mảng sáng tối rõ, nét vẽ tinh tế, màu rực rỡ. Giữ nguyên bố cục và nhận dạng người trong ảnh; chất lượng cao, sắc nét.",
        "Ghibli" to "Biến ảnh đính kèm thành tranh theo phong cách hoạt hình Studio Ghibli: màu pastel ấm, nền vẽ tay mềm mại, ánh sáng tự nhiên. Giữ nguyên bố cục và khuôn mặt; độ phân giải cao, chi tiết rõ.",
        "Manga" to "Chuyển ảnh đính kèm thành trang manga đen trắng: nét mực sắc, screentone chấm bán sắc, bóng đổ bằng hatching. Giữ nguyên khuôn mặt và bố cục; không thêm chữ, không thêm khung truyện; nét sắc, độ phân giải cao.",
        "Comic" to "Biến ảnh đính kèm thành tranh truyện comic kiểu Mỹ: viền mực đậm, màu mảng rực, chấm bán sắc ở vùng tối, tương phản mạnh. Giữ nguyên nhận dạng và bố cục; không thêm bóng thoại hay chữ; sắc nét, chất lượng cao.",
        "Biếm hoạ" to "Vẽ ảnh đính kèm thành tranh biếm hoạ vui nhộn: phóng đại nhẹ đầu, mắt, mũi, nụ cười nhưng vẫn nhận ra người, nét hài hước thân thiện, không xúc phạm hay làm xấu. Giữ nguyên bố cục; nét sắc, màu sống động, độ phân giải cao.",
        "Chibi" to "Chuyển người trong ảnh đính kèm thành nhân vật chibi dễ thương: đầu to, thân nhỏ, mắt tròn lấp lánh, tông màu pastel. Giữ nguyên trang phục, màu tóc, đặc điểm nhận dạng và bối cảnh; nét sạch, sắc nét.",
        "Màu nước" to "Vẽ lại ảnh đính kèm bằng tranh màu nước: màu loang nhẹ, mép mềm, hạt giấy thật, vùng trắng chừa lại tự nhiên. Giữ nguyên bố cục và khuôn mặt dễ nhận ra; không làm mờ chi tiết chính.",
        "Chì phác thảo" to "Biến ảnh đính kèm thành bản phác thảo bút chì trên giấy: nét chì mảnh, đổ bóng bằng hatching, tông xám tinh tế. Giữ nguyên bố cục, khuôn mặt và tỉ lệ; chi tiết rõ, độ phân giải cao.",
        "Vẽ tay mực" to "Vẽ lại ảnh đính kèm bằng bút mực đen nét tay (line art), thêm chút màu loang nhẹ. Nét liền mạch, chi tiết tinh tế. Giữ nguyên bố cục, khuôn mặt và tỉ lệ khung hình.",
        "Sơn dầu" to "Biến ảnh đính kèm thành tranh sơn dầu cổ điển: nét cọ thấy rõ, màu dày, ánh sáng ấm. Giữ nguyên bố cục, khuôn mặt nhận ra được và tỉ lệ; chất lượng cao.",
        "Pixar 3D" to "Chuyển ảnh đính kèm thành nhân vật hoạt hình 3D kiểu phim Pixar: da mịn, mắt biểu cảm, ánh sáng điện ảnh mềm. Giữ nguyên đặc điểm khuôn mặt, trang phục, bố cục và nền; độ phân giải cao, sắc nét.",
        "Pop art" to "Biến ảnh đính kèm thành tranh pop art kiểu Warhol/Lichtenstein: màu cơ bản rực, chấm bán sắc, viền đen đậm. Giữ nguyên khuôn mặt nhận ra được và bố cục; không thêm chữ; nét sắc.",
        "Poster retro" to "Chuyển ảnh đính kèm thành poster in cổ thập niên 60–70: bảng màu ít, ngả vàng ấm, hạt in nhẹ. Giữ nguyên bố cục và khuôn mặt; không thêm chữ hay logo; chi tiết rõ.",
        "Pixel art" to "Biến ảnh đính kèm thành pixel art 16-bit tinh xảo, bảng màu giới hạn, viền pixel sắc. Giữ nguyên bố cục và nhận dạng nhân vật; không làm mờ.",
        "Đen trắng" to "Chuyển ảnh đính kèm sang đen trắng nghệ thuật: tương phản đẹp, vùng sáng tối cân bằng, chi tiết da và tóc rõ. Giữ nguyên bố cục, khuôn mặt và độ phân giải gốc; không thêm hạt nhiễu quá mức.",
        "Làm nét" to "Cải thiện chất lượng ảnh đính kèm: làm nét, khử nhiễu, cân bằng sáng và màu tự nhiên. Không đổi khuôn mặt, bố cục hay màu da; không thêm hay bớt chi tiết; giữ độ phân giải cao nhất.",
        "Đổi nền biển" to "Giữ nguyên người và vật thể chính trong ảnh đính kèm, thay nền thành bãi biển lúc hoàng hôn, ánh sáng nền khớp với người, viền tách nền tự nhiên. Không đổi khuôn mặt, trang phục; sắc nét, độ phân giải cao.",
        "Điện ảnh" to "Chỉnh ảnh đính kèm theo phong cách điện ảnh: tông màu cam–xanh, tương phản mềm, ánh sáng có chiều sâu, nền hơi mờ nhẹ. Giữ nguyên khuôn mặt, bố cục và độ phân giải; không thêm chữ hay viền đen.",
    )
}
