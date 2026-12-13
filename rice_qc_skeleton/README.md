# Rice QC · Đếm hạt trên ảnh

Ứng dụng Flutter cho Android. Có thể dò vị trí hạt trên ảnh rồi xác nhận hoặc đếm thủ công. Phần trăm được tính trên số điểm đã đánh dấu, không quy đổi sang khối lượng.

## Dò hạt ngoại tuyến từ phiên bản 0.4

1. Rải hạt thành một lớp trên khay xanh đậm hoặc đen nhám. Để hở viền khay, tách các hạt và tránh bóng tay, đèn chói, nền có chữ. Chọn **Gạo** hoặc **Lúa** rồi chụp từ trên xuống.
2. Khi ảnh chưa có điểm, bấm **Dò hạt**. Vòng vàng là gợi ý, chưa cộng vào tổng. Nếu không có vòng nào, chụp lại gần hơn hoặc đếm thủ công.
3. Phóng to bằng hai ngón để thấy rõ các hạt sát nhau. Chọn nhóm, ví dụ **Hạt gãy**, rồi chạm các vòng tương ứng. Chạm chỗ trống trên hạt bị bỏ sót để thêm điểm. Nhấn giữ vòng vàng để loại gợi ý sai hoặc nhấn giữ ô đã đếm để xóa. Chọn lại nhóm và chạm để sửa.
4. Rà tất cả các vòng còn lại. Nếu cùng nhóm, chọn nhóm đó và bấm **Duyệt hết**. Hộp thoại hiển thị tên nhóm và số điểm sắp thêm. Bấm **Xem lại** nếu cần sửa. **Bỏ gợi ý** bỏ các vòng còn lại và giữ nguyên những điểm đã đếm.
5. **Hoàn tác** khôi phục lần xử lý gần nhất, kể cả khi duyệt nhiều hạt một lúc. **Lưu** chỉ hoạt động khi có ít nhất một điểm đã đếm và không còn vòng vàng.

Ví dụ, ảnh có 50 vòng vàng. Bỏ 2 vòng do phản sáng, chọn 3 hạt gãy và duyệt 45 hạt còn lại vào nhóm hạt tốt. Kết quả là 48 hạt, trong đó 3/48 là hạt gãy. Nếu còn thiếu hạt, bổ sung trước khi lưu.

Bộ dò dựa vào độ tương phản. Hạt sẫm màu, dính thành cụm hoặc chạm viền có thể bị bỏ sót. Đốm sáng và tạp chất có thể tạo vòng thừa. Hãy đối chiếu với số đếm tay trước khi dùng kết quả. Không dùng gợi ý để kết luận chất lượng hay quyết định giá.

## Đếm thủ công

1. Chọn **Gạo** hoặc **Lúa**, sau đó chọn **Chụp** hoặc **Chọn ảnh**.
2. Chọn nhóm hạt. Phóng to bằng hai ngón tay rồi chạm một lần vào mỗi hạt cần đếm. Ô xanh đánh dấu hạt tốt, ô đỏ đánh dấu các nhóm còn lại.
3. Nếu chạm nhầm, bấm **Hoàn tác**. Ví dụ, đánh dấu ba hạt tốt và một hạt gãy sẽ cho 4 điểm, trong đó hạt gãy chiếm 25,0%.
4. Bấm **Lưu** để lưu bản tóm tắt và tọa độ tương đối vào thư mục tài liệu riêng của ứng dụng. Tệp không chứa ảnh. Lưu trước khi đổi mẫu hoặc đóng ứng dụng.
5. **Mô phỏng** hiển thị 24 ô mẫu cố định. Không dùng kết quả này để phân hạng, định giá hay mua bán. Ứng dụng không cho lưu số liệu mô phỏng.

## Mã mẫu, lịch sử và CSV

- Khi lưu, nhập mã mẫu (ví dụ `QC-001`) hoặc để trống để dùng mã theo ngày giờ. Dùng tối đa 40 ký tự gồm chữ A–Z, số, dấu gạch nối, dấu gạch dưới hoặc dấu chấm. Mở đầu bằng chữ hoặc số. Nếu kiểm lại cùng một mẫu, có thể thêm đuôi `-02` để giữ cả hai lần đếm.
- Chọn biểu tượng **Lịch sử mẫu**. Lọc theo **Gạo**, **Lúa**, mã mẫu hoặc ngày dạng `2026-12-12`. Chạm một dòng để xem số điểm và tỷ lệ từng nhóm.
- Bấm **Xuất CSV** và chọn nơi lưu trên Android. Nút cho biết số mẫu sau lọc. Mỗi dòng là một mẫu. Ô trống là nhóm không áp dụng cho loại mẫu đó. Số 0 là nhóm có áp dụng nhưng chưa có điểm nào được gắn nhãn đó.
- Nếu Excel hiển thị một cột duy nhất, dùng **Dữ liệu → Từ văn bản/CSV**, chọn UTF-8 và dấu phẩy. Chọn kiểu văn bản cho mã mẫu để giữ số 0 ở đầu.
- Dữ liệu lưu trên thiết bị. Xuất CSV trước khi gỡ ứng dụng hoặc cài lại bằng APK ký bằng khóa khác. CSV lưu tổng hợp, không gồm hình ảnh và tọa độ. Không có chức năng khôi phục từ CSV.
- Báo cáo thủ công phiên bản 0.2 trong cùng thư mục được cấp mã theo tên tệp khi đọc. Ứng dụng bỏ qua tệp lỗi, không ghi đè hay xóa chúng.

## Kiểm tra ngoại tuyến

- Chụp ảnh xong, bật chế độ máy bay và thử đếm, hoàn tác, lưu.
- Đổi loại mẫu khi chưa lưu và chọn **Ở lại**. Các điểm phải được giữ nguyên.
- Khi xác nhận đổi loại mẫu, bộ đếm phải về 0.
- Lưu cùng mã hai lần. Lần thứ hai cần bị chặn. Mở lịch sử và lọc theo mã đầu tiên để kiểm tra.
- Khi không có kết quả trong bộ lọc, nút xuất CSV phải bị khóa.
- Ảnh ngang và dọc phải giữ nguyên tỷ lệ. Khi phóng to, các ô phải đi theo ảnh.

## Kiểm tra bộ dò với mẫu tại chỗ

- Đếm tay một mẫu nhỏ, ví dụ 50 hạt, rồi chụp một ảnh rải thưa và một ảnh có vài hạt chạm nhau.
- Ghi riêng số hạt bị bỏ sót và số vòng thừa. Hai lỗi này có thể bù nhau dù tổng gợi ý bằng số đếm tay.
- Thử xác nhận vài vòng, loại một vòng, hoàn tác, duyệt nhóm và lưu. Đối chiếu lại mã, số lượng và nhóm hạt trong CSV.
- Lặp lại cho lúa và gạo. Ảnh công khai dùng thử không đại diện cho từng giống, điện thoại và điều kiện ánh sáng thực tế.

## Developer notes

The worker processes at most 1024 pixels on the long side. It suppresses blue backgrounds, thresholds the histogram with Otsu's method and a contrast floor, then proposes centers of connected distance cores. This can split narrow contacts but does not fully segment overlapping grains. See the [rice imaging study](https://pmc.ncbi.nlm.nih.gov/articles/PMC10048426/) and the [OpenCV distance transform example](https://docs.opencv.org/4.13.0/d3/db4/tutorial_py_watershed.html) for background. The app implements its own Dart code and does not require OpenCV.

Manual labels are the reference data. No trained model ships with this prototype. Adding a model file alone cannot enable inference. A future integration must implement and validate image preprocessing, model invocation, output decoding and coordinate mapping.

See [the repository guide](../README.md) for the reproducible Android build and tests. Report issues with the Android version, sample type, steps, expected count and actual count. Share only photos you have permission to publish.
