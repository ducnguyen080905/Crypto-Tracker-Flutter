# Crypto Tracker — Ứng dụng Theo dõi Thị trường, Phân tích Định lượng AI & Quản lý Danh mục Đầu tư Tiền điện tử

> **Đề tài:** Xây dựng ứng dụng theo dõi thị trường, phân tích định lượng AI và quản lý danh mục đầu tư tiền điện tử (Crypto Tracker)  
> **Nhóm thực hiện:** Nhóm 9 — Lớp PM28.12  
> **Sinh viên thực hiện:** Nguyễn Anh Đức, Vũ Khắc Như  
> **Giảng viên hướng dẫn:** Hoàng Văn Hậu  

---

## Liên kết chính thức

- **Trang giới thiệu & Tải App (GitHub Pages + Video Demo 60s):** https://ducnguyen080905.github.io/Crypto-Tracker-Flutter/
- **Tải bản cài đặt Android (`v1.0.0` APK):** https://github.com/ducnguyen080905/Crypto-Tracker-Flutter/releases/tag/v1.0.0
- **Đóng góp ý kiến / Báo lỗi:** https://github.com/ducnguyen080905/Crypto-Tracker-Flutter/issues/new

---

## Tính năng chính

1. **Thị trường tiền điện tử Live USD**
   - Đồng bộ giá, vốn hóa, khối lượng 24h và BTC Dominance từ **Crypto.com Exchange API v1** và **CoinGecko API v3**.
   - Bộ lọc thông minh (*Tất cả*, *Đề xuất mua*, *Tăng mạnh*, *Giảm mạnh*), Xu hướng 24h, Watchlist và Tin tức **Cointelegraph RSS**.
2. **Biểu đồ kỹ thuật đa khung thời gian**
   - Tương tác trực quan với 6 khung `1H`, `24H`, `7D`, `1M`, `3M`, `1Y` cùng thông số Cao/Thấp 24h, cung lưu hành, ATH/ATL.
3. **Phân tích định lượng 5 chỉ báo & Trợ lý AI**
   - Chấm điểm minh bạch 5 chỉ báo kỹ thuật (*Động lượng 24h*, *Xu hướng 7 ngày*, *RSI(14) Wilder*, *Vị trí biên độ 24h*, *Thanh khoản*) kèm giải thích cơ sở khuyến nghị (`SignalBasisCard`) và dự báo vùng giá 24h (`AIPredictionCard`).
   - Hỗ trợ hỏi đáp AI (Gemini AI khi cấu hình `GEMINI_API_KEY`, tự động fallback mô hình định lượng cục bộ).
4. **Quản lý danh mục đầu tư (Portfolio) & Stripe Sandbox**
   - Ghi nhận giao dịch Mua/Bán theo USD, tính giá vốn trung bình (WAC), Lãi/Lỗ tạm tính & đã chốt, biểu đồ tròn phân bổ tài sản (`AllocationDonut`).
   - Mô phỏng cổng thanh toán **Stripe Sandbox (Test Mode)** bằng thẻ thử nghiệm, không phát sinh giao dịch tiền thật.
5. **Xác thực & Hồ sơ người dùng (Firebase)**
   - Đăng ký / Đăng nhập qua **Firebase Authentication** và lưu hồ sơ người dùng trên **Cloud Firestore**.

---

## Thông tin bản phát hành Android (`v1.0.0`)

- **Package ID:** `com.nhom9.cryptotracker`
- **Version:** `1.0.0+1`
- **File APK:** `crypto-tracker-v1.0.0-release.apk` (`51.3 MB`)
- **SHA-256:** `A7E777BE5621905BA84DB657805FDF9706DD3EA3CF9D52309A52D7A0B0612B40`

## Chạy dự án từ mã nguồn

```bash
flutter pub get
# Chạy mặc định (chế độ phân tích định lượng cục bộ & Stripe Sandbox Demo)
flutter run

# Hoặc chạy kèm API key cục bộ (tạo file dart_defines.json từ dart_defines.example.json)
flutter run --dart-define-from-file=dart_defines.json
```
