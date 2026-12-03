extends RefCounted

# Chữ tiếng Việt hiển thị trong màn chơi chính.
const GAME_TITLE := "Đền Vọng Âm"
const AREA_NAMES: Array[String] = ["Cầu đổ", "Hồ chứa ngầm", "Sảnh tượng", "Địa cung"]
const CONTROLS_LEFT := "Trái"
const CONTROLS_RIGHT := "Phải"
const CONTROLS_JUMP := "Nhảy"
const CONTROLS_INTERACT := "Tương tác"
const PAUSE := "Tạm dừng"
const RESUME := "Tiếp tục"
const RESTART := "Chơi lại"
const RESTART_FROM_BEGINNING := "Chơi lại từ đầu"
const KEY_NUMBER_FORMAT := "Phím %d"
const KEY_ESCAPE := "Phím Esc"
const CLUE_COUNT_LABEL := "Dấu khắc"
const LANTERN_COUNT_LABEL := "Đèn cổ"
const COUNT_FORMAT := "%s  %d / 3"

# ID phục vụ logic và hình vẽ. Tên hiển thị nằm trong SYMBOL_LABELS.
const SYMBOL_SUN := "sun"
const SYMBOL_LEAF := "leaf"
const SYMBOL_WAVE := "wave"
const SYMBOL_LABELS: Dictionary[String, String] = {
	SYMBOL_SUN: "Mặt trời",
	SYMBOL_LEAF: "Lá",
	SYMBOL_WAVE: "Sóng",
}
const PUZZLE_TITLE := "Cánh cửa ký hiệu"
const PUZZLE_INSTRUCTIONS := "Chọn ba dấu khắc theo thứ tự gặp trên đường."
const PUZZLE_FIRST := "Chọn dấu đầu tiên."
const PUZZLE_NEXT := "Chọn dấu tiếp theo."
const PUZZLE_WRONG := "Thứ tự chưa đúng. Hãy thử lại."
const PUZZLE_CLEAR := "Xóa lượt chọn"
const PUZZLE_CLOSE := "Quay lại tìm dấu"
const COMPLETION_TITLE := "Đã qua " + GAME_TITLE
const TIME_FORMAT := "Thời gian  %d:%02d"

# Biển chỉ đường và chữ khắc trong cảnh.
const WORLD_SIGN_JUMP := "Nhảy qua khe"
const WORLD_SIGN_MOVING := "Qua bệ di động"
const WORLD_SIGN_WAIT := "Chờ bệ đến gần"
const WORLD_MURAL_INDEX_FORMAT := "DẤU KHẮC %s"
const WORLD_GATE_TITLE := "CỬA VỌNG ÂM"
const WORLD_SEAL_TITLE := "PHONG ẤN"
const WORLD_EXIT_TITLE := "LỐI RA"

# Gợi ý theo vị trí và thông báo tiến độ.
const INTRO_HINT := "Nhớ thứ tự các dấu khắc trên đường."
const GATE_INTERACTION_FORMAT := "Mở cửa ký hiệu · E hoặc %s"
const GATE_MISSING_HINT_FORMAT := "Cửa ký hiệu · cần đủ %d dấu khắc (đã gặp %d)"
const GATE_MISSING_NOTICE_FORMAT := "Bạn mới gặp %d / %d dấu khắc. Hãy quay lại tìm đủ rồi mở cửa."
const LANTERN_INTERACTION_FORMAT := "Thắp đèn cổ · E hoặc %s"
const SEAL_NEEDS_LANTERNS := "Thắp đủ ba đèn cổ để mở lối ra"
const SEAL_NEEDS_LANTERNS_NOTICE := SEAL_NEEDS_LANTERNS + "."
const BRIDGE_RAISING := "Chờ cầu đá nâng lên."
const BRIDGE_READY := "Cầu đá đã nâng."
const SEAL_OPEN := "Ba đèn đã cháy. Lối ra mở rồi."
const CHECKPOINT_LIT := "Đã thắp đèn hồi sinh"
const CHECKPOINT_RESPAWN := "Trở lại đèn hồi sinh"
const GATE_OPEN := "Cửa đã mở. Đi tiếp xuống địa cung."


static func symbol_label(symbol_id: String) -> String:
	return SYMBOL_LABELS.get(symbol_id, symbol_id)
