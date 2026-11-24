# task_merge

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Build bản chạy

Bản Windows và bản macOS dùng chung toàn bộ code Dart/UI, chỉ khác phần runner:
cả hai đều có tên app **Task Merge**, icon từ `assets/icon.png`, cửa sổ 800×600
canh giữa màn hình, và tự lấy token từ GitHub CLI (`gh auth token`) nếu máy đã
`gh auth login`.

- **macOS / Android:** `./build_release.sh` → `release/macos/Task Merge.app`,
  `release/android/Task Merge.apk`
- **Windows:** `build_windows.bat` → `release/windows/Task Merge.exe`

Yêu cầu khi build trên Windows:

1. Visual Studio (workload *Desktop development with C++*).
2. Bật **Developer Mode** (`start ms-settings:developers`) — Flutter cần symlink
   để build plugin.
