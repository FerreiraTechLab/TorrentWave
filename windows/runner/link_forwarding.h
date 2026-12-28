#ifndef RUNNER_LINK_FORWARDING_H_
#define RUNNER_LINK_FORWARDING_H_

#include <windows.h>

#include <string>
#include <vector>

// Título da janela; também serve para achar a instância que já está aberta.
inline constexpr wchar_t kWindowTitle[] = L"TorrentWave";

// Identifica as mensagens WM_COPYDATA trocadas entre instâncias ("TWLK").
inline constexpr ULONG_PTR kLinkMessageId = 0x54574C4B;

// Link magnet ou caminho absoluto de um .torrent entre os argumentos, em UTF-8.
// Vazio se não houver.
std::string LinkFromArguments(const std::vector<std::string>& arguments);

// Entrega o link à instância já aberta e traz a janela dela para a frente.
void ForwardToRunningInstance(const std::string& link);

#endif  // RUNNER_LINK_FORWARDING_H_
