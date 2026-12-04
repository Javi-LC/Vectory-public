#include "flutter_window.h"

#include <optional>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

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

  relative_pointer_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "vectory.ui_lab/relative_pointer",
          &flutter::StandardMethodCodec::GetInstance());
  relative_pointer_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "start") {
          if (EnableRelativePointer()) {
            result->Success();
          } else {
            result->Error("relative_pointer_unavailable",
                          "Windows Raw Input could not be registered.");
          }
        } else if (call.method_name() == "stop") {
          DisableRelativePointer();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  window_chrome_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "vectory.ui_lab/window_chrome",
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
  DisableRelativePointer(false);
  relative_pointer_channel_.reset();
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
  if (message == WM_INPUT && relative_pointer_enabled_) {
    HandleRawMouseInput(reinterpret_cast<HRAWINPUT>(lparam));
  } else if ((message == WM_KILLFOCUS || message == WM_CANCELMODE) &&
             relative_pointer_enabled_) {
    DisableRelativePointer();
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

bool FlutterWindow::EnableRelativePointer() {
  if (relative_pointer_enabled_) {
    return true;
  }

  RAWINPUTDEVICE device = {};
  device.usUsagePage = 0x01;
  device.usUsage = 0x02;
  device.dwFlags = RIDEV_INPUTSINK;
  device.hwndTarget = GetHandle();
  if (!RegisterRawInputDevices(&device, 1, sizeof(device))) {
    return false;
  }

  GetCursorPos(&relative_pointer_restore_position_);
  SetCapture(GetHandle());
  while (ShowCursor(FALSE) >= 0) {
  }
  relative_pointer_enabled_ = true;
  return true;
}

void FlutterWindow::DisableRelativePointer(bool restore_position) {
  if (!relative_pointer_enabled_) {
    return;
  }

  relative_pointer_enabled_ = false;
  ReleaseCapture();
  while (ShowCursor(TRUE) < 0) {
  }
  if (restore_position) {
    SetCursorPos(relative_pointer_restore_position_.x,
                 relative_pointer_restore_position_.y);
  }
}

void FlutterWindow::HandleRawMouseInput(HRAWINPUT input) {
  UINT size = 0;
  if (GetRawInputData(input, RID_INPUT, nullptr, &size,
                      sizeof(RAWINPUTHEADER)) != 0 ||
      size == 0) {
    return;
  }

  std::vector<BYTE> buffer(size);
  if (GetRawInputData(input, RID_INPUT, buffer.data(), &size,
                      sizeof(RAWINPUTHEADER)) != size) {
    return;
  }

  const auto* raw = reinterpret_cast<const RAWINPUT*>(buffer.data());
  if (raw->header.dwType != RIM_TYPEMOUSE) {
    return;
  }

  const RAWMOUSE& mouse = raw->data.mouse;
  if ((mouse.usButtonFlags & RI_MOUSE_LEFT_BUTTON_UP) != 0) {
    if (relative_pointer_channel_) {
      relative_pointer_channel_->InvokeMethod(
          "released", std::make_unique<flutter::EncodableValue>());
    }
    DisableRelativePointer();
    return;
  }

  if ((mouse.lLastX != 0 || mouse.lLastY != 0) &&
      relative_pointer_channel_) {
    flutter::EncodableList delta = {
        flutter::EncodableValue(static_cast<double>(mouse.lLastX)),
        flutter::EncodableValue(static_cast<double>(mouse.lLastY)),
    };
    relative_pointer_channel_->InvokeMethod(
        "delta", std::make_unique<flutter::EncodableValue>(delta));
  }
}
