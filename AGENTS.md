# AGENTS.md: Đền Vọng Âm

Hướng dẫn cho agent lập trình (Codex hoặc tương tự) khi làm việc trong repo này. Trả lời và giao tiếp với chủ repo bằng tiếng Việt.

## Tổng quan

Game giải đố đi ngang (platformer 2D) cho Android, tên "Đền Vọng Âm". Godot **4.7**, GDScript, renderer GL Compatibility, khung hình 1152x648, xoay ngang (`window/handheld/orientation=4`). Cảnh chính là `res://prototype/stage.tscn` (`run/main_scene` trong `project.godot`).

Mã điều khiển nhân vật và điểm hồi sinh dựa trên mẫu Windy-Codes 2d-platformer-template (MIT), nằm trong `Template/`.

## Cấu trúc

- `prototype/stage.gd`: điều khiển màn chơi. Địa hình, hai bệ đá trượt, 7 điểm hồi sinh, bốn khu (`Area`: Cầu đổ, Hồ chứa ngầm, Sảnh tượng, Địa cung), ba dấu khắc, cửa ký hiệu, ba đèn cổ, hai cầu đá, lối ra. Tiến độ nằm ở đây: `clues_found`, `gate_open`, `crypt_lanterns_lit`, `crypt_seal_open`.
- `prototype/interface.gd`: HUD, nút cảm ứng (`TouchScreenButton`, nút di chuyển có `passby_press`), bảng câu đố, tạm dừng, màn hoàn thành. Xử lý nút Back Android (`NOTIFICATION_WM_GO_BACK_REQUEST`) và phím Esc.
- `prototype/scenery.gd`: toàn bộ phần vẽ phong cảnh bằng `_draw` (tệp lớn, khoảng 42 KB).
- `prototype/crypt_bridge.gd`: cầu đá (`AnimatableBody2D`) nâng lên khi thắp đèn.
- `prototype/art/`, `prototype/actor/`: ảnh nền, bộ hoạt ảnh nhân vật (`survivor_frames.tres`); biểu tượng launcher ở `prototype/art/mobile/`.
- `Template/`: mã mẫu (người chơi, điểm hồi sinh, chuyển cảnh, tài nguyên demo).
- Autoload: `ScoreManager` (`Template/Scrips/Globle_Scripts/Score_manager.gd`) và `SceneTransitions`.

## Cơ chế cần giữ nguyên

- **Hồi sinh:** `check_point.gd` gán `body.chack_point` cho nhân vật; `stage.gd::_respawn()` gọi `player.Respwnable_Death(0)` để đưa nhân vật về điểm hồi sinh gần nhất mà không đặt lại tiến độ.
- **Câu đố cửa ký hiệu:** chỉ mở bảng khi đã gặp đủ ba dấu khắc (`MURALS`). Nút đáp án được đảo mỗi lần mở bảng. Thứ tự đúng là thứ tự gặp trên đường (Mặt trời, Lá, Sóng). Nhập sai thì xóa lượt chọn và cho thử lại; nhập đúng thì mở cửa.
- **Nhân vật:** không nhảy đôi (`Can_Double_Jump = false`), `SPEED = 205`, `JUMP_VELOCITY = -405`, đặt trong `prototype/stage.tscn`.
- **Cảm ứng:** phải giữ hướng và nhảy được cùng lúc bằng hai ngón; nút Back Android phải tạm dừng, tiếp tục hoặc đóng bảng câu đố.

## Quy ước

- GDScript thụt lề bằng tab, dùng kiểu tĩnh khi có thể. Chữ hiển thị cho người chơi bằng tiếng Việt.
- Một số tên bị sai chính tả do kế thừa từ mẫu: `Scrips`, `Globle_Scripts`, `Chack_point`, `chack_point`, `Respwnable_Death`. Không đổi tên nếu chưa cập nhật mọi tham chiếu (`project.godot`, các tệp `.tscn`).
- Không đổi `package/unique_name` (`com.kelalunglnt.denvongam`) của preset "Android" trong `export_presets.cfg`.
- Không đưa khóa ký (`*.keystore`, `*.jks`, `export_credentials.cfg`) lên repo. Chỉ ký debug. Không phát hành lên Google Play nếu chủ repo chưa yêu cầu rõ.
- Không sửa thẳng `main`: làm trên nhánh riêng, mở Pull Request, không tự merge.
- Không viết lại game. Giữ bốn khu hiện có, hình ảnh, nút cảm ứng và cơ chế hồi sinh trừ khi được yêu cầu khác.

## Lệnh hữu ích

- Chạy thử: mở `project.godot` bằng Godot 4.7 rồi nhấn F5.
- Nhập tài nguyên không giao diện: `godot --headless --path . --import`
- Kiểm tra cú pháp một script (cờ `--check-only` theo tài liệu Godot, chưa được thử trên dự án này): `godot --headless --path . --check-only --script res://prototype/stage.gd`
- APK debug: chạy workflow `.github/workflows/build-android.yml` (tab Actions, Run workflow, hoặc tự chạy trên PR vào `main`). Tải `DenVongAm-debug.apk` ở mục Artifacts của lượt chạy.

## Trạng thái kiểm thử (ghi ngày 2026-12-03)

- Godot 4.7.2 đã nhập tài nguyên thành công với `--headless --path . --import`.
- Bài kiểm thử headless tạm thời xác nhận cửa chặn khi còn thiếu dấu, thứ tự nút thay đổi khi mở bảng, nhập sai được thử lại và nhập đúng mở cửa. Sau khi rơi, các dấu khắc, cửa, đèn, cầu đã nâng và phong ấn vẫn giữ trạng thái.
- Cảm ứng đa điểm và nút Back chưa được kiểm thử trên thiết bị Android hoặc trình giả lập Android.
- Xem kết quả build và tệp APK trong tab Actions của Pull Request.
- Cập nhật mục này mỗi khi bạn thực sự chạy được kiểm thử hoặc build.

## Hướng phát triển (chỉ làm khi chủ repo bảo)

Chủ repo muốn câu đố giống Inside hoặc Little Nightmares thay vì bảng trắc nghiệm: câu đố nằm trong môi trường (đẩy thùng, bệ áp lực, cần gạt, cửa), có mối đe dọa rượt đuổi, không dùng chữ, chết nhanh và hồi sinh ngay đầu phòng. Gợi ý lát cắt đầu tiên gồm ba phòng: phòng đẩy thùng để leo bậc cao, phòng đặt thùng lên bệ áp lực để mở cửa, phòng chạy trốn kẻ rượt đuổi qua khe hẹp. Làm lát cắt này trên nhánh riêng và hỏi lại chủ repo trước khi bỏ câu đố hiện có.
