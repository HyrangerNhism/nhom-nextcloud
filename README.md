# Đồ án nhóm – Nextcloud (Điện toán đám mây)

Dịch vụ lưu trữ và chia sẻ tệp **Nextcloud** chạy trên hạ tầng ảo hóa tự dựng, truy cập công khai tại **https://drive.shamikin.id.vn**.

## Kiến trúc

```
Internet ──HTTPS──> Cloudflare (DNS, TLS, HSTS)
                        │  Cloudflare Tunnel (kết nối ra ngoài, không mở cổng)
                        ▼
 VMware Workstation → ESXi 8
 ├─ svc  (vùng dịch vụ)   VPS-Net 192.168.100.30 | Data-Net 10.10.20.10
 │    Docker: nextcloud (127.0.0.1:8080), redis, cron + cloudflared
 │    Làm NAT gateway cho vùng dữ liệu
 └─ data (vùng dữ liệu)   Data-Net 10.10.20.20 (không có đường ra trực tiếp)
      PostgreSQL 16 – chỉ nhận kết nối từ 10.10.20.10

Quản trị: SSH chỉ qua Tailscale (tailscale0), đăng nhập bằng khóa, không mật khẩu, không root.
```

## Bảo mật đã áp dụng
- Không mở cổng nào ra Internet: web đi qua Cloudflare Tunnel, Nextcloud chỉ nghe trên 127.0.0.1.
- Tách 2 vùng mạng; CSDL không có địa chỉ ra Internet trực tiếp, chỉ nhận kết nối từ svc (pg_hba + ufw).
- ufw mặc định chặn vào; SSH chỉ cho phép trên giao diện Tailscale.
- SSH: tắt mật khẩu, tắt root; Fail2ban cho sshd; tự động cập nhật bảo mật (unattended-upgrades).
- HTTPS bắt buộc + HSTS ở Cloudflare.
- Bí mật (mật khẩu CSDL, admin, Redis) nằm trong `.env` trên máy chủ, **không có trong repo** (xem `.env.example`).

## Cấu trúc repo
| Đường dẫn | Mô tả |
|---|---|
| `scripts/svc-setup.sh` | Mạng 2 card, NAT cho vùng dữ liệu, ufw, SSH |
| `scripts/data-setup.sh` | Cấu hình máy dữ liệu |
| `scripts/pg-setup.sh` | Cài PostgreSQL, tạo CSDL/role cho Nextcloud (`sudo DBPASS=... bash`) |
| `scripts/harden.sh` | Fail2ban, unattended-upgrades, tắt dịch vụ thừa |
| `scripts/add-member.sh` | Tạo tài khoản sudo cho thành viên (khóa SSH) |
| `nextcloud/compose.yml` | Docker Compose: app, redis, cron |
| `nextcloud/.env.example` | Mẫu biến môi trường (chép thành `.env` và đổi giá trị) |
| `nextcloud/nextcloud-setup.sh` | Cài Docker, tạo `.env`, khởi chạy và cấu hình Nextcloud |
| `nextcloud/nc-users.sh` | Tạo 10 người dùng (2 GB) + tài khoản giảng viên (5 GB) |
| `docs/` | Tài liệu, phân công, báo cáo |

## Thứ tự triển khai
1. Trên svc: `sudo bash scripts/svc-setup.sh`, rồi `sudo bash scripts/harden.sh`
2. Trên data: `sudo bash scripts/data-setup.sh`, `sudo DBPASS=<mk> bash scripts/pg-setup.sh`, `sudo bash scripts/harden.sh`
3. Trên svc: `sudo DBPASS=<mk> bash nextcloud/nextcloud-setup.sh`, rồi `sudo bash nextcloud/nc-users.sh`
4. Cài `cloudflared` với token của tunnel (token **không** lưu trong repo), route `drive.shamikin.id.vn → http://localhost:8080`

## Quy tắc khi đóng góp
- Không commit `.env`, `nc-users.csv`, khóa SSH riêng hay token (đã chặn trong `.gitignore`).
- Mỗi người làm trên nhánh riêng, mở Pull Request để nhóm xem trước khi gộp.
