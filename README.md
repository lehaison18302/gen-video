# gen-video — Video vũ trụ ngắn bằng game engine (Godot) + tự động đăng YouTube

Mọi hình ảnh được **dựng thủ tục (procedural) bằng Godot 4** (hố đen ray-march, siêu tân tinh, tinh vân bụi, hành tinh, tín hiệu vô tuyến, cấu trúc Dyson...) nên **không cần AI sinh video**, không cần tải asset, render được trên card đồ họa tích hợp.

```
content/<NN-chu-de>/plan.json   ← kịch bản + tham số cảnh + metadata YouTube (nguồn chính)
content/<NN-chu-de>/plan.md     ← bản đọc được, tự sinh
engine/                         ← project Godot (cảnh 3D + shader)
pipeline/                       ← Python: TTS → timeline → nhạc → render → ghép → upload
bin/godot/                      ← Godot 4.8 (đã tải sẵn)
build/<chu-de>/                 ← file trung gian (frames, audio, timeline)
output/<chu-de>.mp4             ← video 1080x1920 cuối cùng
secrets/                        ← client_secret.json, token.json (KHÔNG chia sẻ)
```

## Cài đặt (1 lần)
```powershell
cd D:\tool\gen-video
python -m pip install -r requirements.txt
python pipeline/run.py doctor        # kiểm tra ffmpeg, godot, thư viện, YouTube
```

## Dùng hằng ngày
```powershell
python pipeline/run.py list                         # xem các chủ đề
python pipeline/run.py preview black-hole           # ảnh xem nhanh mỗi cảnh (độ phân giải thấp)
python pipeline/run.py build black-hole --scale 0.5 # video thử nửa độ phân giải
python pipeline/run.py build black-hole             # video đầy đủ 1080x1920 -> output/
python pipeline/run.py build all
python pipeline/run.py upload black-hole            # đăng lên YouTube (mặc định: private)
python pipeline/run.py auto                         # build + upload chủ đề kế tiếp chưa đăng
python pipeline/run.py ideate "Sao neutron"         # nhờ Gemini viết plan mới
```

## Thêm chủ đề mới
Tạo `content/05-ten-chu-de/plan.json` (copy một plan có sẵn). Mỗi cảnh chọn `type`:

| type | hiển thị | tham số chính |
|---|---|---|
| `black_hole` | hố đen + đĩa bồi tụ, bẻ cong ánh sáng (ray-march) | `r`,`az`,`el` = camera `[đầu,cuối]`, `bright` |
| `supernova` | sao → sụp đổ → nổ / hố đen | `collapse_at`, `remnant` (`nebula`/`black_hole`) |
| `galaxy` | thiên hà xoắn ốc | `arms`, `spin`, `r`,`el`,`az` |
| `nebula` | `style`: `fly` bay qua mây, `pillars`, `shell` (tàn dư), `grain` (hạt bụi) | `palette`, `z`, `r` |
| `planet` | hành tinh `earth`/`alien`/`ice` | `streaks` (sao băng), `sun_az` |
| `signal` | sóng vô tuyến lan truyền | `col`, `speed` |
| `dyson` | siêu cấu trúc bao quanh sao | `fill`, `dimming` |

Mỗi cảnh: `narration` (lời đọc — viết số bằng chữ), `overlays` (chữ lớn), `sfx` (`boom`/`riser`/`ping`), `params`.
Thời lượng cảnh tự tính theo độ dài giọng đọc.

## Thiết lập YouTube (1 lần)
1. Vào https://console.cloud.google.com → tạo Project → **APIs & Services → Library → YouTube Data API v3 → Enable**.
2. **OAuth consent screen**: loại *External*, thêm email Google đang sở hữu kênh vào *Test users*, rồi bấm **Publish app** (chuyển sang *In production*) — nếu để *Testing*, token hết hạn sau 7 ngày và tự động hóa sẽ hỏng.
3. **Credentials → Create credentials → OAuth client ID → Desktop app** → tải JSON → lưu thành `secrets/client_secret.json`.
4. Chạy `python pipeline/run.py auth`, đăng nhập bằng tài khoản chủ kênh, cấp quyền upload. Token lưu ở `secrets/token.json`.
5. **Lưu ý quan trọng**: video upload qua API từ project *chưa được audit* sẽ bị YouTube **khóa ở chế độ riêng tư**. Để đăng công khai tự động, nộp form *YouTube API Services – Audit and Quota Extension*. Trong lúc chờ, đăng private rồi chuyển Public thủ công trong YouTube Studio. Hạn mức mặc định 10.000 đơn vị/ngày; mỗi upload tốn 1.600 → tối đa ~6 video/ngày.

### Tự chạy theo lịch (Windows Task Scheduler)
```powershell
schtasks /Create /SC DAILY /ST 19:00 /TN "gen-video-auto" /TR "D:\tool\gen-video\run_auto.bat"
```

## Gemini (tùy chọn)
`ideate` dùng Gemini để viết plan. Đặt khóa API (lấy tại https://aistudio.google.com/apikey) vào biến môi trường `GEMINI_API_KEY` hoặc file `secrets/gemini_api_key.txt`; hoặc cài Gemini CLI vào PATH. Model chỉnh trong `config.json` → `gemini.model`. Luôn đọc lại `plan.md` và kiểm chứng fact trước khi build.

## Tùy chỉnh
`config.json`: giọng đọc (`tts.voice`, ví dụ `vi-VN-HoaiMyNeural` giọng nữ), độ phân giải, cỡ chữ phụ đề, quyền riêng tư mặc định, tag/mô tả mặc định, `contains_synthetic_media` (khai báo nội dung tổng hợp của YouTube nếu cần).
