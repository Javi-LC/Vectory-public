#include "flutter_window.h"

#include <cstdint>
#include <optional>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

struct ClipboardCloser {
  ~ClipboardCloser() { CloseClipboard(); }
};

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_chrome_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "vectory/window_chrome",
          &flutter::StandardMethodCodec::GetInstance());
  window_chrome_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const HWND window = GetHandle();
        if (!window) {
          result->Error("window_unavailable", "The native window is gone.");
          return;
        }
        if (call.method_name() == "minimize") {
          ShowWindow(window, SW_MINIMIZE);
          result->Success();
        } else if (call.method_name() == "toggleMaximize") {
          ShowWindow(window, IsZoomed(window) ? SW_RESTORE : SW_MAXIMIZE);
          result->Success();
        } else if (call.method_name() == "close") {
          close_authorized_ = true;
          PostMessage(window, WM_CLOSE, 0, 0);
          result->Success();
        } else if (call.method_name() == "drag") {
          ReleaseCapture();
          PostMessage(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  image_clipboard_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "vectory/image_clipboard",
          &flutter::StandardMethodCodec::GetInstance());
  image_clipboard_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != "read") {
          result->NotImplemented();
          return;
        }
        const auto* limit =
            call.arguments() ? std::get_if<int32_t>(call.arguments()) : nullptr;
        if (!limit || *limit <= 0 || *limit > 12 * 1024 * 1024) {
          result->Error("IMAGE_LIMIT", "Invalid image size limit.");
          return;
        }
        const UINT png_format = RegisterClipboardFormatW(L"PNG");
        if (!png_format || !IsClipboardFormatAvailable(png_format) ||
            !OpenClipboard(GetHandle())) {
          result->Success();
          return;
        }
        const ClipboardCloser close_clipboard;
        const HGLOBAL handle = GetClipboardData(png_format);
        const SIZE_T length = handle ? GlobalSize(handle) : 0;
        if (length > static_cast<SIZE_T>(*limit)) {
          result->Error("IMAGE_LIMIT", "La imagen supera el límite de 12 MB.");
          return;
        }
        const auto* data = length ? static_cast<const uint8_t*>(GlobalLock(handle))
                                  : nullptr;
        if (!data) {
          result->Success();
          return;
        }
        std::vector<uint8_t> bytes(data, data + length);
        GlobalUnlock(handle);
        result->Success(flutter::EncodableValue(std::move(bytes)));
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  image_clipboard_channel_.reset();
  window_chrome_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Alt+F4 and the taskbar close command use the same save/discard flow as
  // Flutter's custom button. Only the confirmed Dart action authorizes exit.
  if (message == WM_CLOSE && !close_authorized_ && window_chrome_channel_) {
    window_chrome_channel_->InvokeMethod("requestClose", nullptr);
    return 0;
  }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
