#include "flutter_window.h"

#include <dxgi.h>
#include <flutter/standard_method_codec.h>

#include <cstdint>
#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::string WideToUtf8(const wchar_t* value) {
  if (!value || value[0] == L'\0') {
    return {};
  }
  const int length = WideCharToMultiByte(CP_UTF8, 0, value, -1, nullptr, 0,
                                         nullptr, nullptr);
  if (length <= 1) {
    return {};
  }
  std::string utf8(static_cast<size_t>(length), '\0');
  WideCharToMultiByte(CP_UTF8, 0, value, -1, utf8.data(), length, nullptr,
                      nullptr);
  utf8.resize(static_cast<size_t>(length - 1));
  return utf8;
}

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

  platform_channel_ = std::make_unique<
      flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "vectory/benchmark_platform",
      &flutter::StandardMethodCodec::GetInstance());
  platform_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() == "quit") {
          result->Success();
          PostMessage(GetHandle(), WM_CLOSE, 0, 0);
          return;
        }
        if (call.method_name() != "getPlatformInfo") {
          result->NotImplemented();
          return;
        }

        flutter::EncodableMap values;
        const RECT client = GetClientArea();
        values[flutter::EncodableValue("native_client_width_px")] =
            flutter::EncodableValue(static_cast<int32_t>(client.right));
        values[flutter::EncodableValue("native_client_height_px")] =
            flutter::EncodableValue(static_cast<int32_t>(client.bottom));
        values[flutter::EncodableValue("window_dpi")] =
            flutter::EncodableValue(
                static_cast<int32_t>(GetDpiForWindow(GetHandle())));

        MONITORINFOEX monitor_info{};
        monitor_info.cbSize = sizeof(monitor_info);
        const HMONITOR monitor =
            MonitorFromWindow(GetHandle(), MONITOR_DEFAULTTONEAREST);
        if (GetMonitorInfo(monitor, &monitor_info)) {
          DEVMODE display_mode{};
          display_mode.dmSize = sizeof(display_mode);
          if (EnumDisplaySettings(monitor_info.szDevice, ENUM_CURRENT_SETTINGS,
                                  &display_mode)) {
            values[flutter::EncodableValue("native_refresh_hz")] =
                flutter::EncodableValue(
                    static_cast<int32_t>(display_mode.dmDisplayFrequency));
          }
        }

        IDXGIAdapter* adapter = nullptr;
        if (flutter_controller_->engine()->GetGraphicsAdapter(&adapter) &&
            adapter != nullptr) {
          DXGI_ADAPTER_DESC description{};
          if (SUCCEEDED(adapter->GetDesc(&description))) {
            values[flutter::EncodableValue("graphics_adapter_name")] =
                flutter::EncodableValue(WideToUtf8(description.Description));
            values[flutter::EncodableValue("graphics_adapter_vendor_id")] =
                flutter::EncodableValue(
                    static_cast<int64_t>(description.VendorId));
            values[flutter::EncodableValue("graphics_adapter_device_id")] =
                flutter::EncodableValue(
                    static_cast<int64_t>(description.DeviceId));
            values[flutter::EncodableValue(
                "graphics_adapter_dedicated_vram_mb")] =
                flutter::EncodableValue(static_cast<int64_t>(
                    description.DedicatedVideoMemory / (1024 * 1024)));
            values[flutter::EncodableValue("graphics_adapter_source")] =
                flutter::EncodableValue("flutter_engine_dxgi_adapter");
            values[flutter::EncodableValue("gpu_effective_confirmed")] =
                flutter::EncodableValue(true);
          }
          adapter->Release();
        } else {
          values[flutter::EncodableValue("gpu_effective_confirmed")] =
              flutter::EncodableValue(false);
        }

        result->Success(flutter::EncodableValue(values));
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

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
  platform_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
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
