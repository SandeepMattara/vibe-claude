# Pull All Repos: quy tắc và danh sách repo

Dùng file này để đồng bộ máy khác: so danh sách repo trên app với danh sách bên dưới, thiếu repo nào thì clone thêm.

Cập nhật: 2026-12-23. Tổng **50 repo** = Backend 17 + Frontend 18 + Mobile 14 + Khác 1.

## Quy tắc của app

### 1. Lấy repo
- Quét mọi git repo trong `~/Desktop/Terralogic`, xuống tới 3 cấp thư mục (giống `find -maxdepth 3 -name .git`). Bỏ qua thư mục bắt đầu bằng `.` và `node_modules`.
- Repo ngoài `Terralogic`:
  - Windows: lấy thêm các repo đã bookmark trong SourceTree (`%LOCALAPPDATA%\Atlassian\SourceTree\bookmarks.xml`).
  - macOS: lấy thêm các repo trong danh sách `extraRepos` của `PullAllRepos.swift` (hiện là `~/Desktop/vibe-claude`).
- macOS chỉ nhận thư mục có `.git` là thư mục (`find -type d`). Windows nhận cả `.git` là file (worktree, submodule), nhưng các thư mục đó thường bị bỏ vì trùng remote nên kết quả vẫn như nhau.
- Repo clone mới sẽ hiện ra khi mở app hoặc khi bấm Fetch / Pull.
- Nhiều thư mục cùng remote `origin` thì chỉ giữ 1, chọn thư mục có đường dẫn đứng trước theo thứ tự chữ cái. Khi so remote, app bỏ đuôi `.git` và `/`, không phân biệt hoa thường. Ví dụ: `blazeup-mobile-app-conflicts` và `blazeup-mobile-app-conflicts2` bị bỏ vì trùng remote với `blazeup-mobile-app`.
- Danh sách loại trừ (`Excluded`): `blazeup-mobile-expense-lib-old`.

### 2. Chia nhóm (theo remote và tên thư mục)
Xét lần lượt từ trên xuống, gặp điều kiện nào đúng trước thì vào nhóm đó:

| Nhóm | Điều kiện |
|---|---|
| **Khác** | remote `origin` không thuộc org `blazeupai` (không chứa `/blazeupai/` hay `:blazeupai/`), hoặc không có remote |
| **Mobile** | tên bắt đầu bằng `blazeup-mobile-` |
| **Backend** | tên chứa `microservice` hoặc bắt đầu bằng `BE_` |
| **Frontend** | tất cả repo blazeupai còn lại (subapp, hostapp, harness, product, …) |

Thứ tự nhóm trong app: **Group 1. Backend → Group 2. Frontend → Group 3. Mobile → Group 4. Khác**. Tiêu đề mỗi nhóm bấm vào để mở / thu gọn. Bên cạnh tên nhóm là số repo, bên phải là tổng commit chờ pull hoặc số commit đã pull.

### 3. Sắp xếp
- **Backend, Frontend:** theo tên, A → Z, không phân biệt hoa thường.
- **Mobile:**
  1. `app`, `blazey-lib`, `common-widgets` luôn đứng đầu, theo đúng thứ tự này.
  2. Các repo còn lại sắp theo tên đã bỏ đuôi `-lib`. Nhờ vậy module và lib của nó đứng liền nhau, repo chính trước, lib sau (ví dụ `expense`, `expense-lib`).

### 4. Nút
- **Fetch:** `git fetch --all --prune` mọi repo, rồi báo trạng thái (mới nhất, chờ pull N commit, có thay đổi local, không có upstream, lỗi).
- **Pull:** fetch, rồi chỉ fast-forward (`merge --ff-only`). Repo có thay đổi chưa commit hoặc lệch nhánh thì bỏ qua.
- **1:1** (chỉ repo Mobile, có hộp xác nhận):
  - pull `dev`, `dev_new`, `production`, rồi chuyển về `production`;
  - xoá worktree phụ;
  - xoá nhánh local đã merge hoặc đã push.

  Nhánh có commit chưa push và worktree còn thay đổi thì giữ lại.

## Danh sách repo (đúng thứ tự hiển thị, 1:1 với bản Windows)

Thứ tự nhóm và thứ tự repo trong từng nhóm dưới đây giống hệt app Windows ngày 2026-12-23. Bản macOS phải hiện đúng y như vậy, từ trên xuống dưới.

### Group 1. Backend (17): sắp theo tên A → Z
| # | Thư mục | Remote |
|---|---|---|
| 1 | blazeup-microservice-admin | https://github.com/blazeupai/blazeup-microservice-admin |
| 2 | blazeup-microservice-authentication | https://github.com/blazeupai/blazeup-microservice-authentication |
| 3 | blazeup-microservice-blazey-agent | https://github.com/blazeupai/blazeup-microservice-blazey-agent |
| 4 | blazeup-microservice-crm | https://github.com/blazeupai/blazeup-microservice-crm |
| 5 | blazeup-microservice-documentcentral | https://github.com/blazeupai/blazeup-microservice-documentcentral |
| 6 | blazeup-microservice-employee | https://github.com/blazeupai/blazeup-microservice-employee |
| 7 | blazeup-microservice-employee-recognition | https://github.com/blazeupai/blazeup-microservice-employee-recognition |
| 8 | blazeup-microservice-expense | https://github.com/blazeupai/blazeup-microservice-expense |
| 9 | blazeup-microservice-messaging | https://github.com/blazeupai/blazeup-microservice-messaging |
| 10 | blazeup-microservice-notification | https://github.com/blazeupai/blazeup-microservice-notification |
| 11 | blazeup-microservice-project | https://github.com/blazeupai/blazeup-microservice-project |
| 12 | blazeup-microservice-pulse | https://github.com/blazeupai/blazeup-microservice-pulse |
| 13 | blazeup-microservice-settings | https://github.com/blazeupai/blazeup-microservice-settings |
| 14 | blazeup-microservice-ticket | https://github.com/blazeupai/blazeup-microservice-ticket |
| 15 | blazeup-microservice-time | https://github.com/blazeupai/blazeup-microservice-time |
| 16 | blazeup-microservice-vms | https://github.com/blazeupai/blazeup-microservice-vms |
| 17 | blazeup-microservice-workspace | https://github.com/blazeupai/blazeup-microservice-workspace |

### Group 2. Frontend (18): sắp theo tên A → Z
| # | Thư mục | Remote |
|---|---|---|
| 1 | blazeup-harness | https://github.com/blazeupai/blazeup-harness |
| 2 | blazeup-hostapp | https://github.com/blazeupai/blazeup-hostapp |
| 3 | blazeup-hostapp-login | https://github.com/blazeupai/blazeup-hostapp-login |
| 4 | blazeup-subapp-admin-apps | https://github.com/blazeupai/blazeup-subapp-admin-apps |
| 5 | blazeup-subapp-blazey-agent | https://github.com/blazeupai/blazeup-subapp-blazey-agent |
| 6 | blazeup-subapp-crm | https://github.com/blazeupai/blazeup-subapp-crm |
| 7 | blazeup-subapp-documentcentral | https://github.com/blazeupai/blazeup-subapp-documentcentral |
| 8 | blazeup-subapp-employee | https://github.com/blazeupai/blazeup-subapp-employee |
| 9 | blazeup-subapp-employee-recognition | https://github.com/blazeupai/blazeup-subapp-employee-recognition |
| 10 | blazeup-subapp-expense | https://github.com/blazeupai/blazeup-subapp-expense |
| 11 | blazeup-subapp-messaging | https://github.com/blazeupai/blazeup-subapp-messaging |
| 12 | blazeup-subapp-project | https://github.com/blazeupai/blazeup-subapp-project |
| 13 | blazeup-subapp-pulse | https://github.com/blazeupai/blazeup-subapp-pulse |
| 14 | blazeup-subapp-ticket | https://github.com/blazeupai/blazeup-subapp-ticket |
| 15 | blazeup-subapp-time | https://github.com/blazeupai/blazeup-subapp-time |
| 16 | blazeup-subapp-vms | https://github.com/blazeupai/blazeup-subapp-vms |
| 17 | blazeup-subapp-workspace | https://github.com/blazeupai/blazeup-subapp-workspace |
| 18 | product | https://github.com/blazeupai/blazeup-product |

Ghi chú:
- `product` nằm **bên trong** `blazeup-harness` (`Terralogic/blazeup-harness/product`), không nằm ngay trong `Terralogic`.
- `vibe-claude` không thuộc blazeupai nên nằm ở Group 4. Khác.

### Group 3. Mobile (14): app, blazey-lib, common-widgets trước, sau đó từng cặp module / lib
| # | Thư mục | Remote |
|---|---|---|
| 1 | blazeup-mobile-app | https://github.com/blazeupai/blazeup-mobile-app |
| 2 | blazeup-mobile-blazey-lib | https://github.com/blazeupai/blazeup-mobile-blazey-lib |
| 3 | blazeup-mobile-common-widgets | https://github.com/blazeupai/blazeup-mobile-common-widgets |
| 4 | blazeup-mobile-clockin-clockout-lib | https://github.com/blazeupai/blazeup-mobile-clockin-clockout-lib |
| 5 | blazeup-mobile-expense | https://github.com/blazeupai/blazeup-mobile-expense |
| 6 | blazeup-mobile-expense-lib | https://github.com/blazeupai/blazeup-mobile-expense-lib |
| 7 | blazeup-mobile-messaging | https://github.com/blazeupai/blazeup-mobile-messaging |
| 8 | blazeup-mobile-messaging-lib | https://github.com/blazeupai/blazeup-mobile-messaging-lib |
| 9 | blazeup-mobile-sales | https://github.com/blazeupai/blazeup-mobile-sales |
| 10 | blazeup-mobile-sales-lib | https://github.com/blazeupai/blazeup-mobile-sales-lib |
| 11 | blazeup-mobile-support | https://github.com/blazeupai/blazeup-mobile-support |
| 12 | blazeup-mobile-support-lib | https://github.com/blazeupai/blazeup-mobile-support-lib |
| 13 | blazeup-mobile-vms-attendance-lib | https://github.com/blazeupai/blazeup-mobile-vms-attendance-lib |
| 14 | blazeup-mobile-vms-kiosk | https://github.com/blazeupai/blazeup-mobile-vms-kiosk |

### Group 4. Khác (1): sắp theo tên A → Z
Repo không thuộc org `blazeupai`.

| # | Thư mục | Remote |
|---|---|---|
| 1 | vibe-claude | git@github-sandeep:SandeepMattara/vibe-claude (GitHub báo đã chuyển sang `git@github.com:hungdaica02/vibe-claude.git`) |

- `vibe-claude` nằm ở `~/Desktop/vibe-claude`, **ngoài** `Terralogic`. Windows thấy repo này nhờ bookmark SourceTree, macOS thấy nhờ `extraRepos`. Nếu máy khác để repo này ở chỗ khác thì tổng sẽ là 49; muốn có thì thêm bookmark (Windows) hoặc sửa `extraRepos` (macOS).

## Checklist trên macOS

1. Pull code mới nhất:
   ```sh
   cd ~/Desktop/vibe-claude && git pull
   ```
2. Đọc lại `PullAllRepos/PullAllRepos.swift`, đối chiếu với quy tắc ở đầu file này:
   - `root` = `~/Desktop/Terralogic`;
   - `extraRepos` = `~/Desktop/vibe-claude`;
   - `excluded`;
   - `RepoGroup.of` (thứ tự xét: Khác → Mobile → Backend → Frontend);
   - `mobileKey`;
   - đoạn `.sorted` trong `findRepos`.
3. Build và mở app:
   ```sh
   cd PullAllRepos && ./build.sh
   open ~/Desktop/"Pull All Repos.app"
   ```
4. So app với danh sách ở trên, từ trên xuống:
   - thứ tự nhóm: Group 1. Backend → Group 2. Frontend → Group 3. Mobile → Group 4. Khác;
   - số repo từng nhóm: 17 / 18 / 14 / 1;
   - tên repo trong từng nhóm đúng thứ tự trong bảng.
5. Thiếu repo nào thì clone theo mục bên dưới, rồi bấm Fetch để app quét lại.

Nếu `./build.sh` báo lỗi compile: code Swift này viết trên máy Windows, chưa compile thử, nên cần sửa lỗi theo thông báo của `swiftc`.

## Bổ sung repo thiếu trên máy khác

Clone repo thiếu vào `~/Desktop/Terralogic` (tên thư mục giữ đúng như bảng), rồi mở app hoặc bấm Fetch:

```sh
cd ~/Desktop/Terralogic
git clone https://github.com/blazeupai/<tên-repo>.git
```

Riêng `product` clone vào trong `blazeup-harness`:

```sh
cd ~/Desktop/Terralogic/blazeup-harness
git clone https://github.com/blazeupai/blazeup-product.git product
```

Nếu app hiện đủ 50 repo và số repo từng nhóm khớp với bảng trên (Backend 17 / Frontend 18 / Mobile 14 / Khác 1) là đúng.

## Source và build

| | Source | Build |
|---|---|---|
| macOS | `vibe-claude/PullAllRepos/PullAllRepos.swift` | `./build.sh`, ra `~/Desktop/Pull All Repos.app` |
| Windows | `vibe-claude/PullAllRepos/windows/PullAllRepos.cs` | `powershell -ExecutionPolicy Bypass -File windows\build.ps1`, ra `vibe-claude/PullAllRepos/Pull All Repos.exe` (file exe không commit) |

Hai bản dùng chung các quy tắc trong file này. Sửa quy tắc ở bản nào thì sửa luôn bản kia và cập nhật file này.
