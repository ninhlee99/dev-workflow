<img alt="dev-workflow" src="./assets/logo/logo-light.svg" width="200">

# dev-workflow

[![Version](https://img.shields.io/badge/version-0.4.0-blue)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Hosts](https://img.shields.io/badge/hosts-Claude%20%7C%20Cursor%20%7C%20Codex%20%7C%20Antigravity-purple)](#bắt-đầu-nhanh)

[English](README.md) · **[Tiếng Việt](README.vi.md)** · [日本語](README.ja.md)

**Quy trình giao hàng AI đặt yêu cầu lên hàng đầu** cho Claude Code, Cursor, Codex, và Antigravity: spec rõ ràng → con người xác nhận → TDD → bằng chứng được máy xác minh → triển khai an toàn.

## Tại sao dùng dev-workflow?

Nếu thiếu chốt chặn, AI viết code dễ bỏ sót business rule, làm lệch yêu cầu ban đầu, hoặc báo "xong" khi chưa có bằng chứng test thật.

`dev-workflow` giúp bạn nắm quyền kiểm soát tại các điểm chốt quan trọng:

- **Xác nhận trước khi code**: AI phân tích spec và codebase trước, rồi dừng chờ bạn ký xác nhận (`CONFIRM G3: <tên>`).
- **Không tự bịa "xong"**: Bộ kiểm tra xác định (gate) đối chiếu git diff, lượt chạy test và bằng chứng CI/junit thật — AI không được tự tuyên bố `PASS`.
- **Review & audit trung lập**: Kiểm tra diff độc lập và đối chiếu tính nhất quán ngữ nghĩa trước khi ship.

## Bắt đầu nhanh

### 1. Cài đặt

```bash
git clone https://github.com/ninhlee99/dev-workflow.git
cd dev-workflow
bash install.sh          # mặc định Claude Code; thêm --cursor, --codex, --agy, hoặc --all
```

> Hoặc cài trực tiếp trong Claude Code: `/plugin marketplace add https://github.com/ninhlee99/dev-workflow` → `/plugin install dev-workflow@dev-workflow-marketplace` → `/reload-plugins`.
> Hướng dẫn cài đặt, cập nhật, gỡ theo từng host: [docs/INSTALL.md](./docs/INSTALL.md).

### 2. Chạy trên project bất kỳ

```text
/dev-workflow TICKET-123 https://tracker/TICKET-123
```

Hoặc mô tả trực tiếp không cần link ticket:

```text
/dev-workflow Thêm rate limiting cho endpoint đăng nhập
```

Lần đầu dùng trên codebase? Chạy `/dev-workflow:learning` để AI nắm domain knowledge trước khi làm ticket đầu tiên.

## Cách hoạt động

`/dev-workflow` (alias của `:start`) là điểm vào duy nhất hằng ngày: phân tích một lần, hỏi làm rõ một lần, chờ bạn xác nhận, rồi tự chạy từ implement đến review và test cho tới điểm dừng thật đầu tiên.

```mermaid
%%{init: {"flowchart": {"curve": "basis", "nodeSpacing": 40, "rankSpacing": 55}}}%%
flowchart LR
    start(["/dev-workflow"]):::fast --> spec("spec → clarify<br/>→ confirm → plan"):::default --> build("build"):::fast --> review("review / fix"):::default --> test("test"):::default --> ship("ship → audit"):::gate
    start -. "Sửa lỗi P2 nhỏ" .-> build

    classDef default fill:#f9fafb,stroke:#d1d5db,stroke-width:1px,color:#1f2937,rx:12,ry:12;
    classDef fast fill:#5eead4,stroke:#0d9488,stroke-width:2px,color:#134e4a;
    classDef gate fill:#fcd34d,stroke:#b45309,stroke-width:2px,color:#78350f;
    linkStyle default stroke:#d1d5db,stroke-width:1.5px
```

- **Sửa lỗi P2 nhỏ (Trivial)** đi thẳng vào `build` (xem tiêu chí tại [USER-GUIDE.vi.md §3.2](./docs/USER-GUIDE.vi.md#32-bắt-đầu-một-ticket)).
- **Yêu cầu lớn / Epic** bắt đầu bằng `/dev-workflow:decompose` để tách thành các ticket con độc lập rồi chạy luồng này cho từng ticket con.

## Các lệnh chính

### Dùng hằng ngày

| Lệnh | Khi nào dùng |
|------|--------------|
| `/dev-workflow <ticket>` | Bắt đầu và chạy trọn luồng một ticket (`:start`) |
| `/dev-workflow:decompose` | Tách epic hoặc yêu cầu nhiều phần thành ticket con |
| `/dev-workflow:learning` | Nạp domain knowledge cho project mới |
| `/dev-workflow:coaching` | Dạy hoặc sửa business rule ngoài phạm vi ticket |
| `/dev-workflow:status` | Xem trạng thái project, gate, và bước tiếp theo |
| `/dev-workflow:clean` | Lưu trữ worklog sau khi hoàn thành ticket |

### Chạy từng bước (khi cần điều khiển thủ công)

`:spec` → `:clarify` → `:confirm` → `:plan` → `:build` → `:review` / `:fix` → `:test` → `:ship` → `:audit` (cùng `:check` và `:feedback`).
Xem đầy đủ 19 lệnh và tham số tại [docs/USER-GUIDE.vi.md §4](./docs/USER-GUIDE.vi.md#4-bảng-tra-cứu-nhanh-các-lệnh).

## Mức độ rủi ro (Risk) & Gate

Mỗi ticket được gắn một mức Risk quyết định độ chặt khi kiểm chứng, được thực thi bởi 10 gate cấu trúc (**G0–G9**) và bước **AUDIT** ngữ nghĩa cuối cùng:

| Risk | Phạm vi | Mức kiểm soát |
|------|---------|---------------|
| **P0** | Auth, thanh toán, migration dữ liệu, bảo mật | Gate cứng + review bảo mật + người dùng ký xác nhận chặt |
| **P1** | Logic nghiệp vụ & tính năng cốt lõi | Gate cứng + đầy đủ luồng test & review |
| **P2** | UI nhỏ, tài liệu, sửa lỗi cục bộ | Luồng nhanh (có thể nhảy thẳng vào `build` nếu trivial) |

Xem bảng gate chi tiết tại [USER-GUIDE.vi.md §6](./docs/USER-GUIDE.vi.md#6-các-gate-g0g9--audit-trong-một-bảng), hoặc đặc tả chuẩn tại [references/risk.md](./references/risk.md) và [references/stage-contract.md](./references/stage-contract.md).

## Tài liệu

| Tài liệu | Nội dung |
|----------|----------|
| **[docs/USER-GUIDE.vi.md](./docs/USER-GUIDE.vi.md)** | Hướng dẫn sử dụng hằng ngày: setup, câu confirm, worklog, gate, pilot |
| [docs/INSTALL.md](./docs/INSTALL.md) | Cài đặt, cập nhật, gỡ cài đặt và đường dẫn theo từng host |
| [MARKETPLACE.md](./MARKETPLACE.md) | Cài đặt qua marketplace và smoke test |

**Tài liệu cho người đóng góp & cấu trúc repo:** [STRUCTURE.md](./STRUCTURE.md) · [CONTRIBUTING.md](./CONTRIBUTING.md) · [CHANGELOG.md](./CHANGELOG.md) · [SECURITY.md](./SECURITY.md) · [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) · [references/](./references/)

## Giấy phép

[MIT](LICENSE)
