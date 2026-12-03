# Đền Vọng Âm

Bản chơi thử đi cảnh giải đố đưa người chơi qua Cầu đổ lúc hoàng hôn, các bệ đá di động trong Hồ chứa ngầm và cửa khóa ở Sảnh tượng. Quan sát ba dấu khắc trên đường rồi nhập chúng theo thứ tự gặp từ trái sang phải để mở đường xuống Địa cung. Cửa chỉ mở bảng câu đố khi đã gặp đủ ba dấu khắc, và vị trí các nút đáp án được đảo mỗi lần mở bảng. Trong Địa cung, thắp ba đèn cổ để nâng hai cầu đá và mở lối ra. Điểm hồi sinh giữ các dấu đã thấy, đèn đã thắp và cầu đã nâng.

Mở `project.godot` trong Godot **4.7** và nhấn **F5**. Trên điện thoại, xoay ngang màn hình.

Sửa lời nhắc, nút, biển chỉ đường và tên dấu khắc trong [`prototype/text_vi.gd`](prototype/text_vi.gd). Hướng dẫn bàn giao cho Claude Code nằm trong [`CLAUDE.md`](CLAUDE.md).

Để tạo APK cài thử trên Android, cài Android SDK và mẫu xuất tương ứng với phiên bản Godot, rồi chọn preset **Android** và xuất bản debug. App hỗ trợ ARM 32 bit và 64 bit. Nút Quay lại của Android tạm dừng, tiếp tục hoặc đóng bảng câu đố theo màn hình đang mở.

Có thể tạo APK debug bằng GitHub Actions: vào tab **Actions**, chọn **Build Android APK** rồi **Run workflow** (workflow cũng tự chạy cho mỗi Pull Request vào `main`). Tệp `DenVongAm-debug.apk` nằm ở mục **Artifacts** của lượt chạy. APK chỉ ký bằng khóa debug được tạo trong lượt chạy, không dùng để phát hành lên Google Play và không có khóa nào được lưu trong repo.

| Hành động | Bàn phím | Cảm ứng |
| --- | --- | --- |
| Di chuyển | ← / → hoặc A / D | Trái / Phải |
| Nhảy | Space | Nhảy |
| Mở bảng câu đố hoặc thắp đèn cổ khi đứng gần | E | Tương tác |
| Chọn ký hiệu theo nút trên bảng | 1 / 2 / 3 hoặc chuột | Chạm ký hiệu |
| Đóng bảng để đi tiếp | Esc | Quay lại tìm dấu |
| Tạm dừng hoặc tiếp tục khi đang đi cảnh | Esc | Tạm dừng hoặc Tiếp tục |

Màn mới nằm trong `prototype/stage.tscn`. Toàn cảnh và chất liệu phong cảnh nằm trong `prototype/art/`, còn bộ hoạt ảnh nhân vật nằm trong `prototype/actor/`. Hai màn mẫu nằm trong `Template/Scenes/Levels/Demo_level/` và có thể chạy riêng bằng **F6** trong trình biên tập Godot. Phần mã điều khiển và điểm hồi sinh dựa trên mẫu Windy-Codes, ghi công theo giấy phép và nguồn tài nguyên ở phần dưới.

## Godot 2D Platformer Template

A simple and reusable **2D platformer template for Godot 4**, designed to give you a solid starting point for your next platformer game.

The goal of this project is to provide the common systems you would normally have to build from scratch, while keeping the project easy to understand, modify, and expand.

## ✨ Features

### Player
- Player movement
- Jumping
- Jump buffering
- Coyote time
- Double jump
- Health system
- Damage and death

### Player Animations
- Idle
- Run
- Jump
- Double jump
- Damage
- Death

### Enemies
- Normal enemy
  - Walks between points
  - Can be configured to toggle movement
- Exploding enemy
  - Explodes when the player enters its detection range
- Charging enemy
  - Detects the player and charges toward them

### UI
- Player health bar
- Fruit counter

### Gameplay
- Checkpoints
- Checkpoint flags
- Finish flag
- Collectibles
- Scene transitions
- Death and respawn system
- Two example demo levels

### Audio
- Sound effects

## 🎮 Why use this template?

Starting a platformer from an empty Godot project can mean spending a lot of time implementing the same basic systems over and over.

This template gives you a working foundation so you can spend more time on your **gameplay, levels, art, and ideas**.

The project is also designed to be easy to modify. You can change or remove individual systems and build your own mechanics on top of the existing foundation.

## 🔌 Dependencies

This project does **not** require any third-party plugins or addons.

It uses Godot's built-in systems and is designed to work without additional dependencies.

## 📦 What's Included?

- Player scene
- Enemy scenes
- Example levels
- Reusable gameplay systems
- UI systems
- Example assets
- GDScript source code

## 🎨 Assets & Credits

The demo levels use CC0 assets from:

- **Pixel Adventure** by Pixel Frog
- **Platformer Game Assets** by Brackeys

These assets are used for the example/demo content of the template.

Please check the included asset credits and original licenses for the respective asset packs.

The template includes the Doto font family under the SIL Open Font License 1.1. See `Template/Assets/Fonts/doto/OFL.txt`.

## 🛠️ Built With

**Godot 4**

No third-party plugins or addons are required.

## 📜 License

The original code and project files are released under the **MIT License**.

The third-party assets included in the demo project are provided under their respective licenses.

See the included `LICENSE` file for the complete license information.

## 🚀 Getting Started

1. Download the project.
2. Import it into Godot 4.
3. Open the project.
4. Run the demo level.
5. Explore the included scenes and scripts.
6. Modify the template and start building your own platformer!

## 💡 Made For

This template can be useful for:

- Beginners learning Godot
- Game jam developers
- Developers starting a new platformer
- Developers who want a reusable 2D platformer foundation

---

**Made by Windy-codez**
