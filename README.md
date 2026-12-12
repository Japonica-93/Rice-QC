# Rice QC

**Đếm hạt trên ảnh lúa và gạo • Android • Flutter**

Rice QC helps field teams label individual grains on a phone. Tap each grain to record a category, compare counts and export a local text report. Manual counts and the simulated overlay are separate. No trained classifier is bundled.

## Sử dụng

1. Chọn loại mẫu, mở ảnh rồi chọn nhóm hạt cần đánh dấu.
2. Phóng to và chạm từng hạt. Dùng **Hoàn tác** nếu đếm nhầm.
3. Bấm **Lưu** trước khi đổi mẫu. Báo cáo ghi số điểm, tỷ lệ theo số điểm và tọa độ tương đối. Người dùng tự xác định từng nhóm hạt.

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

## Contributions

Please include the device, Android version and reproduction steps. For discrepancies, include the expected and observed counts. Use synthetic data or photos cleared for public sharing. Do not attach identifying information or farm records.

## License

The [MIT license](LICENSE) covers the original source code only. Logos, images, datasets, third-party models and third-party software are excluded from that grant. Their respective owners retain their rights.
