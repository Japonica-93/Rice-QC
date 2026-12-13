# Rice QC

**Đếm hạt trên ảnh lúa và gạo • Android • Flutter**

Rice QC helps field teams label individual grains on a phone. Use offline location suggestions or mark grains by hand. Only user-reviewed labels enter saved reports, sample history and CSV exports. The simulation stays separate. The app has no trained defect classifier.

## Sử dụng

1. Chọn **Gạo** hoặc **Lúa**. Rải hạt cách nhau trên nền xanh đậm hoặc đen nhám. Chụp thẳng từ trên xuống, đủ sáng và chừa viền trống.
2. Bấm **Dò hạt** trước khi đánh dấu. Các vòng vàng là vị trí chờ kiểm tra. Ảnh được xử lý ngay trên điện thoại.
3. Phóng to bằng hai ngón. Chọn nhóm rồi chạm vòng vàng để xác nhận. Chạm hạt bị bỏ sót để thêm, nhấn giữ một điểm để xóa.
4. Nếu các hạt còn lại cùng nhóm, kiểm tra nhóm đã chọn rồi bấm **Duyệt hết** và xác nhận. **Bỏ gợi ý** chỉ bỏ các vòng vàng. **Hoàn tác** khôi phục thao tác gần nhất.
5. Khi hết vòng vàng, bấm **Lưu** và nhập mã mẫu. Mở **Lịch sử mẫu** để lọc và xuất CSV.

Có thể bỏ qua **Dò hạt** và chạm để đếm thủ công ngay từ đầu. Ảnh có hạt chồng lên nhau, bị cắt ở mép, quá tối hoặc chói sáng dễ đếm sai. Người kiểm tự quyết định nhóm hạt.

**Giới hạn.** Ba hạt tốt và một hạt gãy cho kết quả 25% hạt gãy theo số đếm. Không dùng tỷ lệ này thay cho tỷ lệ theo khối lượng. Chế độ mô phỏng chỉ để thử giao diện.

[Hướng dẫn thử ngoại tuyến và đổi mẫu](rice_qc_skeleton/README.md)

## Android build and verification

Use Flutter 3.38.5, JDK 17 and the Android SDK. From the repository root, run the commands below in Bash using a fresh build directory.

```bash
flutter create --no-pub --platforms=android --org com.company --project-name rice_qc build_app
cp -R rice_qc_skeleton/{android,lib,assets,test,pubspec.yaml} build_app/
cd build_app
flutter pub get
flutter analyze --no-pub --no-fatal-infos lib test/sample_log_test.dart
flutter test --no-pub test/sample_log_test.dart
flutter build apk --debug --no-pub
```

The APK is in `build_app/build/app/outputs/flutter-apk/app-debug.apk`. The [manual Android workflow](https://github.com/Japonica-93/Rice-QC/actions/workflows/flutter-android.yml) also generates a SHA-256 checksum. This is a debug build for testing.

The optional **Check five public rice photos** workflow input downloads [five external JPEGs](https://github.com/NikhilKP631197/Count-Total-Rice-Grains-Total-Broken-Rice-Grains/tree/f680330c67cc31f1ba25a89dfb786286eb26328c/data/test) to the temporary runner directory and checks SHA-256 digests before decoding. Set `RICE_QC_FIXTURES` to a local directory containing `image_1.jpg` through `image_5.jpg` to repeat this smoke test locally. It verifies image processing and review boundaries. It does not measure accuracy. No test photos are bundled with the app.

## Contributions

Please include the device, Android version and reproduction steps. For discrepancies, include the expected and observed counts. Use synthetic data or photos cleared for public sharing. Do not attach identifying information or farm records.

## License

The [MIT license](LICENSE) covers the original source code only. Logos, images, datasets, third-party models and third-party software are excluded from that grant. Their respective owners retain their rights.
