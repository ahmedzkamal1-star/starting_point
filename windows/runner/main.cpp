#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

// ─── Single Instance Handling ────────────────────────────────────────
const wchar_t* kMutexName = L"Global\\OnePixel_SingleInstance_Mutex";

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  
  // Check if another instance is already running
  HANDLE hMutex = CreateMutex(NULL, TRUE, kMutexName);
  if (GetLastError() == ERROR_ALREADY_EXISTS) {
    // Match the title set in Dart: "One Pixel"
    HWND hwnd = FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"One Pixel");
    if (!hwnd) {
      hwnd = FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"one_pixel");
    }

    if (hwnd) {
      ShowWindow(hwnd, SW_SHOW);
      SetForegroundWindow(hwnd);

      // Pass command line arguments (Deep Link) to the existing instance
      int argc;
      wchar_t** argv = CommandLineToArgvW(GetCommandLineW(), &argc);
      if (argv != nullptr && argc > 1) {
        std::wstring args = argv[1];
        COPYDATASTRUCT cds;
        cds.dwData = 0;
        cds.cbData = static_cast<DWORD>((args.length() + 1) * sizeof(wchar_t));
        cds.lpData = const_cast<wchar_t*>(args.c_str());
        SendMessage(hwnd, WM_COPYDATA, reinterpret_cast<WPARAM>(hwnd), reinterpret_cast<LPARAM>(&cds));
        LocalFree(argv);
      }
    }
    return 0; // Exit this instance
  }

  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  std::vector<std::string> command_line_arguments = GetCommandLineArguments();
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"One Pixel", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  
  if (hMutex) {
    ReleaseMutex(hMutex);
    CloseHandle(hMutex);
  }

  return EXIT_SUCCESS;
}
