package com.leicalook.app.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leicalook.app.R

const val LR_LINK = "https://lightroom.adobe.com/learn/discover"

data class GuideInfo(val title: String, val subtitle: String)

val GUIDES = listOf(
    GuideInfo("Lấy thông số từ Lightroom", "Tạo filter từ preset trong cộng đồng Lightroom"),
    GuideInfo("Chỉnh ảnh và lưu ảnh", "Chọn ảnh, áp filter, lưu ở chất lượng gốc"),
    GuideInfo("Thêm filter bằng QR, ảnh hoặc mã", "Quét QR, nhận diện từ ảnh, nhập mã vivo"),
    GuideInfo("Yêu thích, Gợi ý và nhóm", "Sắp xếp và tìm filter nhanh"),
    GuideInfo("Sao lưu và khôi phục", "Giữ filter khi đổi máy hoặc cài lại app"),
)

@Composable
fun GuideScreen(index: Int, onClose: () -> Unit, onGoAdd: () -> Unit) {
    BackHandler(onBack = onClose)
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background, contentColor = MaterialTheme.colorScheme.onBackground) {
        Column(Modifier.fillMaxSize().statusBarsPadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = onClose) { Text("← Quay lại", color = LeicaRed) }
                Text(GUIDES[index].title, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f).padding(end = 12.dp), maxLines = 1)
            }
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                when (index) {
                    0 -> LightroomGuide(onGoAdd)
                    1 -> SimpleGuide(
                        "Chọn ảnh" to "Tab Chỉnh ảnh → “Chọn ảnh từ thư viện”. Muốn giữ nguyên EXIF/GPS thì chọn “Chọn từ file”. Hỗ trợ JPEG, PNG, HEIC, WebP…",
                        "Chọn filter" to "Mở sẵn tab Gợi ý (10 filter đẹp nhất cho ảnh của bạn), hoặc chọn nhóm bên dưới. Chạm giữ ảnh để xem ảnh gốc, kéo thanh Cường độ để giảm nhẹ filter.",
                        "Chỉnh lại" to "Nút “Chỉnh lại” mở toàn bộ thông số: tone, màu, đường cong, Color Grading, Calibration… Giữ yên rồi kéo mới chỉnh đồ thị đường cong; vuốt thường để cuộn.",
                        "Lưu ảnh" to "Bấm “Lưu ảnh”. App xử lý ở độ phân giải gốc, không resize, lưu vào album LeicaLook và hiện hộp thoại xác nhận có nút “Xem ảnh”. Xoá GPS/EXIF, đổi định dạng ở tab Cài đặt.",
                        "Nhiều ảnh cùng lúc" to "Nút “Hàng loạt”: chọn nhiều ảnh, chọn một filter, app lưu thành bản sao.",
                    )
                    2 -> SimpleGuide(
                        "Quét QR" to "Tab Thêm → “Mở camera”, hướng vào QR trên thẻ filter (vivo hoặc Leica Look). Dùng nút zoom/đèn nếu QR nhỏ hoặc tối.",
                        "Nhận diện từ ảnh" to "Chọn ảnh thẻ filter hoặc ảnh có QR. Không có QR thì app ước lượng filter từ màu sắc ảnh.",
                        "Từ nhiều ảnh mẫu" to "Chọn nhiều ảnh cùng một kiểu filter — càng nhiều ảnh (nội dung khác nhau) càng sát.",
                        "Nhập mã" to "Dán mã dạng #EAcAET8A…# của vivo, hoặc đường dẫn lấy từ QR.",
                        "Chia sẻ filter của bạn" to "Tab Bộ lọc → bấm “QR” ở một filter để hiện mã QR hoặc lưu thẻ filter thành ảnh cho người khác quét.",
                    )
                    3 -> SimpleGuide(
                        "Yêu thích" to "Bấm ★ hoặc chạm giữ một filter để thêm vào nhóm Yêu thích.",
                        "Gợi ý" to "App chấm điểm mọi filter trên chính ảnh bạn đang mở (phơi sáng, tương phản, màu, cháy sáng…) rồi chọn 10 filter đẹp nhất, đánh số 1–10.",
                        "Nhóm" to "Khi lưu hoặc thêm filter, chọn nhóm có sẵn hoặc “＋ Nhóm mới” để đặt tên riêng. Filter bạn hay dùng tự nổi lên đầu mỗi nhóm.",
                        "Tìm filter" to "Tab Bộ lọc: ô tìm kiếm, chip nhóm, và bấm tiêu đề nhóm để thu gọn/mở rộng.",
                    )
                    else -> SimpleGuide(
                        "Sao lưu" to "Tab Bộ lọc → “Sao lưu” để lưu toàn bộ filter của bạn, mục yêu thích và lượt dùng ra file .json.",
                        "Khôi phục" to "Tab Bộ lọc → “Khôi phục” rồi chọn file .json. Filter được gộp vào máy hiện tại, không ghi đè.",
                        "Lưu ý" to "App không có quyền Internet và không tự sao lưu lên đâu cả. Hãy chép file .json sang nơi an toàn.",
                    )
                }
            }
        }
    }
}

@Composable
private fun LightroomGuide(onGoAdd: () -> Unit) {
    val ctx = LocalContext.current
    Text(
        "Lightroom có sẵn hàng nghìn preset miễn phí trong cộng đồng. Chỉ cần chụp phần thông số của preset, app sẽ đọc chữ ngay trên máy và tạo filter tương ứng.",
        style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant,
    )

    StepCard(1, "Vào cộng đồng Lightroom") {
        Text("Mở trang cộng đồng (Discover) của Lightroom bằng trình duyệt trên điện thoại hoặc máy tính:", style = MaterialTheme.typography.bodyMedium)
        Text(LR_LINK, color = LeicaRed, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Medium)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(onClick = { runCatching { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(LR_LINK)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } }) { Text("Mở trang") }
            OutlinedButton(onClick = {
                (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("link", LR_LINK))
            }) { Text("Sao chép link") }
        }
        Text("Chỉ mở link trong trình duyệt của máy bạn. Chính app Leica Look không kết nối mạng.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }

    StepCard(2, "Chọn preset ưa thích") {
        Text("Duyệt các preset và bấm vào preset bạn thích. Khoanh đỏ là dải preset/biến thể bên dưới ảnh.", style = MaterialTheme.typography.bodyMedium)
        GuideImage(R.drawable.guide_lr_step2)
    }

    StepCard(3, "Chỉ chụp phần thông số") {
        Text("Cột bên phải (tab “Chỉnh sửa”) liệt kê toàn bộ thông số của preset (khoanh đỏ). Hãy chụp màn hình rồi cắt, chỉ giữ phần thông số:", style = MaterialTheme.typography.bodyMedium)
        GuideImage(R.drawable.guide_lr_step3)
        Text("Ảnh sau khi cắt (ví dụ):", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(top = 4.dp))
        Image(
            painterResource(R.drawable.guide_lr_crop), null,
            modifier = Modifier.align(Alignment.CenterHorizontally).width(170.dp).clip(RoundedCornerShape(8.dp)),
            contentScale = ContentScale.FillWidth,
        )
        Tip("Chữ càng rõ càng tốt: phóng to trình duyệt nếu chữ nhỏ.")
        Tip("Bảng quá dài thì thu nhỏ trang (Ctrl/Cmd và dấu −) để vừa trong một ảnh.")
        Tip("Mục “Bộ pha màu” và “Chỉnh màu”: để thấy đủ vòng tròn màu cùng các số H/S/L trên từng dòng.")
        Tip("Mục “Đường cong điểm” chỉ hiện biểu tượng nên không có số; muốn lấy đường cong hãy chụp riêng đồ thị đường cong.")
    }

    StepCard(4, "Xem thông số và tạo filter") {
        Text("Vào tab Thêm → “Từ thông số Lightroom” → Chọn ảnh (hoặc Chụp ảnh) rồi chọn ảnh bảng thông số.", style = MaterialTheme.typography.bodyMedium)
        Text("App hiện từng dòng đọc được để bạn kiểm tra:", style = MaterialTheme.typography.bodyMedium)
        Legend(Color(0xFF7FD48A), "Xanh: áp dụng đúng giá trị")
        Legend(Gold, "Vàng: quy đổi gần đúng (nhiệt độ Kelvin, hạt, vignette…)")
        Legend(Color(0xFF888888), "Xám: nhận ra nhưng bỏ qua (mặt nạ, ống kính, hình học…)")
        Text("Kiểm tra xong, đặt tên, chọn nhóm (mặc định “Lightroom”, hoặc “＋ Nhóm mới”) rồi bấm Lưu. Filter mới nằm trong nhóm đó, dùng như mọi filter khác.", style = MaterialTheme.typography.bodyMedium)
        OutlinedButton(onClick = onGoAdd) { Text("Mở tab Thêm") }
        Text("Lightroom và app tính màu hơi khác nhau nên kết quả là gần giống. Dùng “Chỉnh lại” để tinh chỉnh nếu cần.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun SimpleGuide(vararg steps: Pair<String, String>) {
    steps.forEachIndexed { i, (title, body) ->
        StepCard(i + 1, title) { Text(body, style = MaterialTheme.typography.bodyMedium) }
    }
}

@Composable
private fun StepCard(number: Int, title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(Modifier.size(26.dp).clip(CircleShape).background(LeicaRed), contentAlignment = Alignment.Center) {
                Text("$number", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            }
            Text(title, style = MaterialTheme.typography.titleMedium)
        }
        content()
    }
}

@Composable
private fun ColumnScope.GuideImage(res: Int) {
    Image(
        painterResource(res), null, contentScale = ContentScale.FillWidth,
        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)),
    )
}

@Composable
private fun Tip(text: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("•", color = LeicaRed, fontWeight = FontWeight.Bold)
        Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun Legend(color: Color, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(Modifier.size(10.dp).clip(CircleShape).background(color))
        Text(text, style = MaterialTheme.typography.bodySmall)
    }
}
