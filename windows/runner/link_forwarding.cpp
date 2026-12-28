#include "link_forwarding.h"

#include <cstring>

#include "utils.h"

namespace {

// Classe usada por win32_window.cpp.
constexpr wchar_t kWindowClass[] = L"FLUTTER_RUNNER_WIN32_WINDOW";

std::wstring Utf16FromUtf8(const std::string& text) {
  const int size = static_cast<int>(text.size());
  const int length =
      ::MultiByteToWideChar(CP_UTF8, 0, text.data(), size, nullptr, 0);
  std::wstring result(static_cast<size_t>(length), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, text.data(), size, result.data(), length);
  return result;
}

// A instância que recebe o caminho pode estar em outra pasta.
std::string AbsolutePath(const std::string& path) {
  const std::wstring wide = Utf16FromUtf8(path);
  const DWORD length = ::GetFullPathNameW(wide.c_str(), 0, nullptr, nullptr);
  if (length == 0) return path;
  std::wstring full(length, L'\0');
  ::GetFullPathNameW(wide.c_str(), length, full.data(), nullptr);
  return Utf8FromUtf16(full.c_str());
}

}  // namespace

std::string LinkFromArguments(const std::vector<std::string>& arguments) {
  for (const std::string& argument : arguments) {
    if (::_strnicmp(argument.c_str(), "magnet:", 7) == 0) return argument;
    if (!argument.empty() && argument[0] != '-') return AbsolutePath(argument);
  }
  return std::string();
}

void ForwardToRunningInstance(const std::string& link) {
  // A outra instância pode ainda estar abrindo a janela.
  HWND window = nullptr;
  for (int attempt = 0; attempt < 50 && window == nullptr; ++attempt) {
    window = ::FindWindowW(kWindowClass, kWindowTitle);
    if (window == nullptr) ::Sleep(100);
  }
  if (window == nullptr) return;

  if (!link.empty()) {
    COPYDATASTRUCT data = {};
    data.dwData = kLinkMessageId;
    data.cbData = static_cast<DWORD>(link.size());
    data.lpData = const_cast<char*>(link.data());
    DWORD_PTR result = 0;
    ::SendMessageTimeoutW(window, WM_COPYDATA, 0,
                          reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG,
                          5000, &result);
  }
  // Antes do primeiro quadro a janela ainda não deve aparecer.
  if (!::IsWindowVisible(window)) return;
  if (::IsIconic(window)) ::ShowWindow(window, SW_RESTORE);
  // Quem o usuário acabou de abrir é este processo, então só ele pode trocar a
  // janela da frente.
  ::SetForegroundWindow(window);
}
