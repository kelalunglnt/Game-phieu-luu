# Đền Vọng Âm

Dự án dùng Godot 4.7 và GDScript. Cảnh chính nằm trong `prototype/stage.tscn`. Đọc `AGENTS.md` để biết cấu trúc, quy ước và cách xuất APK debug.

## Sửa chữ trong game

- Bắt đầu từ `prototype/text_vi.gd`. Tệp này chứa tên khu, HUD, nút cảm ứng, bảng câu đố, biển chỉ đường và thông báo hồi sinh.
- Đổi tên hiển thị của dấu khắc trong `SYMBOL_LABELS`. Giữ các ID `sun`, `leaf`, `wave` để hình vẽ, nút đáp án và điều kiện mở cửa vẫn khớp.
- Giữ số lượng, thứ tự và kiểu của `%s`, `%d`, `%02d` trong chuỗi định dạng. Thử câu dài hơn trong khung hình ngang để tránh cắt chữ trên nút hoặc bảng đố.
- Khi đổi cả tên ứng dụng Android, xem thêm `config/name` trong `project.godot` và `package/name` trong `export_presets.cfg`. Giữ ID gói `com.kelalunglnt.denvongam`.

## Kiểm tra sau khi sửa

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
```

Mở màn chơi bằng F5 để xem chữ trên HUD và bảng câu đố. Nếu sửa tên dấu khắc, kiểm tra tên đó trên bia, trên nút đáp án và trong ô đã chọn. Làm trên nhánh riêng và dùng Pull Request để cập nhật `main`.
