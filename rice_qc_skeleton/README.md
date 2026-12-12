# Rice QC · Đếm hạt trên ảnh

Ứng dụng Flutter cho Android. Dùng ảnh lúa hoặc gạo để ghi nhận từng hạt bằng tay. Phần trăm được tính trên số điểm đã đánh dấu, không quy đổi sang khối lượng.

## Thử một mẫu

1. Chọn **Gạo** hoặc **Lúa**, sau đó chọn **Chụp** hoặc **Chọn ảnh**.
2. Chọn nhóm hạt. Phóng to bằng hai ngón tay rồi chạm một lần vào mỗi hạt cần đếm. Ô xanh đánh dấu hạt tốt, ô đỏ đánh dấu các nhóm còn lại.
3. Nếu chạm nhầm, bấm **Hoàn tác**. Ví dụ, đánh dấu ba hạt tốt và một hạt gãy sẽ cho 4 điểm, trong đó hạt gãy chiếm 25,0%.
4. Bấm **Lưu** để lưu bản tóm tắt và tọa độ tương đối vào thư mục tài liệu riêng của ứng dụng. Tệp không chứa ảnh. Lưu trước khi đổi mẫu hoặc đóng ứng dụng.
5. **Mô phỏng** hiển thị 24 ô mẫu cố định. Không dùng kết quả này để phân hạng, định giá hay mua bán. Ứng dụng không cho lưu số liệu mô phỏng.

## Kiểm tra ngoại tuyến

- Chụp ảnh xong, bật chế độ máy bay và thử đếm, hoàn tác, lưu.
- Đổi loại mẫu khi chưa lưu và chọn **Ở lại**. Các điểm phải được giữ nguyên.
- Khi xác nhận đổi loại mẫu, bộ đếm phải về 0.
- Ảnh ngang và dọc phải giữ nguyên tỷ lệ. Khi phóng to, các ô phải đi theo ảnh.

## Developer notes

Manual labels are the reference data. No trained model ships with this prototype. Adding a model file alone cannot enable inference. A future integration must implement and validate image preprocessing, model invocation, output decoding and coordinate mapping.

See [the repository guide](../README.md) for the reproducible Android build and tests. Report issues with the Android version, sample type, steps, expected count and actual count. Share only photos you have permission to publish.
