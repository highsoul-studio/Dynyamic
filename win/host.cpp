// 윈도우 API를 만지는 곳은 여기 하나다. 무엇을 하는지는 host/host.h에 적혀 있다
#ifndef UNICODE
#define UNICODE
#endif
#define _WIN32_WINNT 0x0A00
#define NOMINMAX
#include <windows.h>
#include <windowsx.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <shellscalingapi.h>
#include <shlobj.h>
#include <tlhelp32.h>
#include <appmodel.h>
#include <roapi.h>
#include <winstring.h>
#include <windows.applicationmodel.h>
#include <commdlg.h>
#include <objbase.h>
#include <bcrypt.h>
#include <icu.h>
#include <initguid.h>
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <mmsystem.h>
#include <algorithm>
#include <string>
#include <vector>
#include <map>
#include <functional>
#include <cstdio>
using std::min; using std::max;
#include <gdiplus.h>
#include "WebView2.h"
#include "host/host.h"
#ifdef _MSC_VER
#pragma comment(lib, "user32")
#pragma comment(lib, "gdi32")
#pragma comment(lib, "gdiplus")
#pragma comment(lib, "dwmapi")
#pragma comment(lib, "shell32")
#pragma comment(lib, "ole32")
#pragma comment(lib, "comdlg32")
#pragma comment(lib, "advapi32")
#pragma comment(lib, "bcrypt")
#pragma comment(lib, "icu")
#pragma comment(lib, "winmm")
#pragma comment(lib, "shcore")
#pragma comment(lib, "mfplat")
#pragma comment(lib, "mfreadwrite")
#pragma comment(lib, "mfuuid")
#endif
using std::wstring; using std::string;

static const IID IID_Ctl2 = {0xc979903e,0xd4ca,0x4228,{0x92,0xeb,0x47,0xee,0x3f,0xa9,0x6e,0xab}};
static string u8(const wchar_t* s) { int n = WideCharToMultiByte(CP_UTF8, 0, s, -1, 0, 0, 0, 0); string r(n ? n - 1 : 0, 0); if (n) WideCharToMultiByte(CP_UTF8, 0, s, -1, &r[0], n, 0, 0); return r; }
static wstring u16(const string& s) { int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), 0, 0); wstring r(n, 0); MultiByteToWideChar(CP_UTF8, 0, s.data(), (int)s.size(), &r[0], n); return r; }

// WebView2 의 답을 받는 자리
template <class I, class... A> struct CB : I {
  std::function<HRESULT(A...)> f; LONG n = 1;
  CB(std::function<HRESULT(A...)> g) : f(g) {}
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID, void** p) override { *p = this; AddRef(); return S_OK; }
  ULONG STDMETHODCALLTYPE AddRef() override { return InterlockedIncrement(&n); }
  ULONG STDMETHODCALLTYPE Release() override { ULONG r = InterlockedDecrement(&n); if (!r) delete this; return r; }
  HRESULT STDMETHODCALLTYPE Invoke(A... a) override { return f(a...); }
};

// 스크롤 막대를 윈도우 11 모양(글 위에 겹치는 가는 막대)으로. 맥처럼 자리를 차지하지 않는다
struct Opt : ICoreWebView2EnvironmentOptions, ICoreWebView2EnvironmentOptions8 {
  static HRESULT str(LPCWSTR s, LPWSTR* v) { *v = s ? (LPWSTR)CoTaskMemAlloc((wcslen(s) + 1) * 2) : 0; if (s) wcscpy(*v, s); return S_OK; }
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID i, void** p) override {
    if (i == IID_ICoreWebView2EnvironmentOptions8) *p = static_cast<ICoreWebView2EnvironmentOptions8*>(this);
    else if (i == IID_IUnknown || i == IID_ICoreWebView2EnvironmentOptions) *p = static_cast<ICoreWebView2EnvironmentOptions*>(this);
    else { *p = 0; return E_NOINTERFACE; } return S_OK; }
  ULONG STDMETHODCALLTYPE AddRef() override { return 1; }
  ULONG STDMETHODCALLTYPE Release() override { return 1; }
  HRESULT STDMETHODCALLTYPE get_AdditionalBrowserArguments(LPWSTR* v) override { return str(0, v); }
  HRESULT STDMETHODCALLTYPE put_AdditionalBrowserArguments(LPCWSTR) override { return S_OK; }
  HRESULT STDMETHODCALLTYPE get_Language(LPWSTR* v) override { return str(0, v); }
  HRESULT STDMETHODCALLTYPE put_Language(LPCWSTR) override { return S_OK; }
  HRESULT STDMETHODCALLTYPE get_TargetCompatibleBrowserVersion(LPWSTR* v) override { return str(L"159.0.4402.0", v); }
  HRESULT STDMETHODCALLTYPE put_TargetCompatibleBrowserVersion(LPCWSTR) override { return S_OK; }
  HRESULT STDMETHODCALLTYPE get_AllowSingleSignOnUsingOSPrimaryAccount(BOOL* v) override { *v = FALSE; return S_OK; }
  HRESULT STDMETHODCALLTYPE put_AllowSingleSignOnUsingOSPrimaryAccount(BOOL) override { return S_OK; }
  HRESULT STDMETHODCALLTYPE get_ScrollBarStyle(COREWEBVIEW2_SCROLLBAR_STYLE* v) override { *v = COREWEBVIEW2_SCROLLBAR_STYLE_FLUENT_OVERLAY; return S_OK; }
  HRESULT STDMETHODCALLTYPE put_ScrollBarStyle(COREWEBVIEW2_SCROLLBAR_STYLE) override { return S_OK; }
};
static Opt opts;

static const IID IID_S9 = {0x0528a73b,0xe92d,0x49f4,{0x92,0x7a,0xe5,0x47,0xdd,0xda,0xa3,0x7d}};
static const int CW = 844, CH = 500;   // 카드 화면의 고정 크기(맥과 같다)
static const wchar_t *CARD = L"DynyamicCard", *PANE = L"DynyamicSettings", *DIM = L"DynyamicDim";

struct Win {
  int id = 0, kind = 0;                // kind: 0 카드, 1 설정, 2 어둠
  HWND h = 0; ICoreWebView2Controller* ctl = 0; ICoreWebView2* web = 0;
  wstring url, script; bool shown = false;
  double mx = 0, y = 0, mw = 0, k = 1, minw = 0, minh = 0;   // 카드: 모니터의 자리와 배율
};
static std::map<int, Win*> wins; static int last = 0;
static host_on on; static HWND app; static wstring data; static ICoreWebView2Environment* env;
static UINT taskbar; static NOTIFYICONDATAW tray = {sizeof tray}; static HICON icon; static wstring menu; static int menuShown = 0;

static int tell(int id, const char* what, const string& text = "") { return on ? on(id, what, text.c_str()) : 0; }
static Win* at(int id) { auto i = wins.find(id); return i == wins.end() ? 0 : i->second; }
static Win* of(HWND h) { for (auto& w : wins) if (w.second->h == h) return w.second; return 0; }
static double scaleOf(HWND h) { UINT d = GetDpiForWindow(h); return d ? d / 96.0 : 1; }
// 메뉴나 창 끌기는 윈도우가 자기 되풀이를 돌린다. 그동안에도 알람이 가도록 1초마다 알린다
struct Beat { Beat() { SetTimer(app, 1, 1000, 0); } ~Beat() { KillTimer(app, 1); } };

static void fit(Win* w) {
  if (!w->ctl) return; RECT r; GetClientRect(w->h, &r);
  if (w->kind == 0) { int cw = int(CW * w->k), ch = int(CH * w->k), x = (r.right - cw) / 2; r = {x, 0, x + cw, ch}; }
  w->ctl->put_Bounds(r);
}
static void attach(Win* w);
static void go(Win* w) { if (w->web && !w->url.empty()) w->web->Navigate(w->url.c_str()); }

static void dress(int id) {   // 화면이 붙은 뒤 한 번
  Win* w = at(id); if (!w || !w->web) return; EventRegistrationToken t;
  ICoreWebView2Controller2* c2 = 0; w->ctl->QueryInterface(IID_Ctl2, (void**)&c2);
  if (c2) { if (w->kind == 0) { COREWEBVIEW2_COLOR k = {0, 0, 0, 0}; c2->put_DefaultBackgroundColor(k); } c2->Release(); }
  ICoreWebView2Settings* s = 0; w->web->get_Settings(&s);
  if (s) {
    s->put_AreDefaultContextMenusEnabled(FALSE); s->put_IsZoomControlEnabled(FALSE); s->put_AreDevToolsEnabled(FALSE); s->put_IsStatusBarEnabled(FALSE);
    ICoreWebView2Settings9* s9 = 0; s->QueryInterface(IID_S9, (void**)&s9); if (s9) { s9->put_IsNonClientRegionSupportEnabled(TRUE); s9->Release(); } s->Release();
  }
  w->web->add_WebMessageReceived(new CB<ICoreWebView2WebMessageReceivedEventHandler, ICoreWebView2*, ICoreWebView2WebMessageReceivedEventArgs*>([id](ICoreWebView2*, ICoreWebView2WebMessageReceivedEventArgs* a) {
    LPWSTR m = 0; a->TryGetWebMessageAsString(&m); if (!m) return S_OK; string x = u8(m); CoTaskMemFree(m); Win* w = at(id); if (!w) return S_OK;
    if (x == "Wmin") ShowWindow(w->h, SW_MINIMIZE);
    else if (x == "Wmax") ShowWindow(w->h, IsZoomed(w->h) ? SW_RESTORE : SW_MAXIMIZE);
    else if (x == "Wx") PostMessageW(w->h, WM_CLOSE, 0, 0);
    else if (x == "drop") {
      ICoreWebView2WebMessageReceivedEventArgs2* a2 = 0; a->QueryInterface(IID_ICoreWebView2WebMessageReceivedEventArgs2, (void**)&a2); if (!a2) return S_OK;
      ICoreWebView2ObjectCollectionView* v = 0; a2->get_AdditionalObjects(&v); a2->Release(); if (!v) return S_OK;
      IUnknown* u = 0; v->GetValueAtIndex(0, &u); v->Release(); if (!u) return S_OK;
      ICoreWebView2File* f = 0; u->QueryInterface(IID_ICoreWebView2File, (void**)&f); u->Release(); if (!f) return S_OK;
      LPWSTR p = 0; f->get_Path(&p); f->Release(); if (p) { string path = u8(p); CoTaskMemFree(p); tell(id, "drop", path); }
    } else tell(id, "msg", x);
    return S_OK; }), &t);
  w->web->add_NavigationCompleted(new CB<ICoreWebView2NavigationCompletedEventHandler, ICoreWebView2*, ICoreWebView2NavigationCompletedEventArgs*>([id](ICoreWebView2*, ICoreWebView2NavigationCompletedEventArgs*) { tell(id, "loaded"); return S_OK; }), &t);
  w->web->add_ProcessFailed(new CB<ICoreWebView2ProcessFailedEventHandler, ICoreWebView2*, ICoreWebView2ProcessFailedEventArgs*>([id](ICoreWebView2*, ICoreWebView2ProcessFailedEventArgs* a) {
    COREWEBVIEW2_PROCESS_FAILED_KIND k; a->get_ProcessFailedKind(&k);
    if (k == COREWEBVIEW2_PROCESS_FAILED_KIND_RENDER_PROCESS_EXITED) tell(id, "crash");
    if (k == COREWEBVIEW2_PROCESS_FAILED_KIND_BROWSER_PROCESS_EXITED) {   // 그리는 것이 통째로 죽었다. 새로 붙이면 같은 주소가 다시 열린다
      tell(id, "gone"); if (Win* w = at(id)) { w->web->Release(); w->ctl->Release(); w->web = 0; w->ctl = 0; attach(w); }
    }
    return S_OK; }), &t);
  // 우리 화면 밖으로는 나가지 않는다
  w->web->add_NavigationStarting(new CB<ICoreWebView2NavigationStartingEventHandler, ICoreWebView2*, ICoreWebView2NavigationStartingEventArgs*>([](ICoreWebView2*, ICoreWebView2NavigationStartingEventArgs* a) {
    LPWSTR u = 0; a->get_Uri(&u); if (u && _wcsnicmp(u, L"file:///", 8) && wcscmp(u, L"about:blank")) a->put_Cancel(TRUE); CoTaskMemFree(u); return S_OK; }), &t);
  w->web->add_NewWindowRequested(new CB<ICoreWebView2NewWindowRequestedEventHandler, ICoreWebView2*, ICoreWebView2NewWindowRequestedEventArgs*>([](ICoreWebView2*, ICoreWebView2NewWindowRequestedEventArgs* a) { a->put_Handled(TRUE); return S_OK; }), &t);
  fit(w); w->ctl->put_IsVisible(w->shown);
  w->web->AddScriptToExecuteOnDocumentCreated(w->script.c_str(), new CB<ICoreWebView2AddScriptToExecuteOnDocumentCreatedCompletedHandler, HRESULT, LPCWSTR>([id](HRESULT, LPCWSTR) { if (Win* w = at(id)) go(w); return S_OK; }));
}
static void attach(Win* w) {
  int id = w->id; if (!env) return;
  env->CreateCoreWebView2Controller(w->h, new CB<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler, HRESULT, ICoreWebView2Controller*>([id](HRESULT r, ICoreWebView2Controller* c) {
    if (FAILED(r) || !c) return r; Win* w = at(id); if (!w) { c->Close(); return S_OK; }
    c->AddRef(); w->ctl = c; c->get_CoreWebView2(&w->web); dress(id); return S_OK; }));
}

static LRESULT CALLBACK cardProc(HWND h, UINT m, WPARAM w, LPARAM l) {
  if (m == WM_MOUSEACTIVATE) return MA_NOACTIVATE;
  if (m == WM_ERASEBKGND) return 1;
  return DefWindowProcW(h, m, w, l);
}
// 창은 윈도우 것이되 제목 줄만 걷어 내고 맥처럼 화면이 끝까지 올라간다. 닫기·최대화·최소화는 화면에 그린다
static LRESULT CALLBACK paneProc(HWND h, UINT m, WPARAM w, LPARAM l) {
  static Beat* beat; Win* p = of(h);
  if (m == WM_NCCALCSIZE && w) { auto c = (NCCALCSIZE_PARAMS*)l; LONG top = c->rgrc[0].top; DefWindowProcW(h, m, w, l); c->rgrc[0].top = top + (IsZoomed(h) ? GetSystemMetrics(SM_CYFRAME) + GetSystemMetrics(SM_CXPADDEDBORDER) : 0); return 0; }
  if (m == WM_GETMINMAXINFO && p) { double k = scaleOf(h); ((MINMAXINFO*)l)->ptMinTrackSize = {LONG((p->minw + 16) * k), LONG((p->minh + 8) * k)}; return 0; }
  if (m == WM_DPICHANGED) { RECT* r = (RECT*)l; SetWindowPos(h, 0, r->left, r->top, r->right - r->left, r->bottom - r->top, SWP_NOZORDER | SWP_NOACTIVATE); return 0; }
  if (m == WM_ENTERSIZEMOVE && !beat) beat = new Beat;
  if (m == WM_EXITSIZEMOVE && beat) { delete beat; beat = 0; if (p) tell(p->id, "moved"); }
  if (m == WM_SIZE && p) { fit(p); return 0; }
  if (m == WM_ACTIVATE && p && LOWORD(w) != WA_INACTIVE) tell(p->id, "front");
  if (m == WM_SETFOCUS && p && p->ctl) { p->ctl->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC); return 0; }
  if (m == WM_CLOSE && p) { int id = p->id; host_visible(id, 0); tell(id, "close"); return 0; }
  return DefWindowProcW(h, m, w, l);
}

// 창 단추와 잡고 끄는 자리. 맥은 창이 그려 주지만 여기서는 화면에 얹는다
static const wchar_t* bar = LR"((()=>{ const go=()=>{ const s=document.createElement('style'); s.textContent=`.wb{display:contents}.wb button{position:fixed;top:0;z-index:9999;width:44px;height:30px;font:10px "Segoe Fluent Icons","Segoe MDL2 Assets";color:var(--wi);background:none}.wb button:hover{background:rgba(128,128,128,.2)}.wb button:not(.x:hover){color:#fff;mix-blend-mode:difference}.wb .min{right:88px}.wb .max{right:44px}.wb .x{right:0}.wb .x:hover{background:#c42b1c;color:#fff}.wg{position:fixed;top:0;left:0;right:132px;height:28px;app-region:drag;z-index:1}`; document.head.append(s);
 const g=document.createElement('div'); g.className='wg'; const b=document.createElement('div'); b.className='wb'; for(const [c,t] of [['min','\uE921'],['max','\uE922'],['x','\uE8BB']]){const e=document.createElement('button'); e.className=c; e.tabIndex=-1; e.textContent=t; e.onclick=()=>chrome.webview.postMessage('W'+c); b.append(e)} document.body.append(g,b) }; document.addEventListener('DOMContentLoaded',go) })())";
static void addTray() { if (tray.hWnd && tray.hIcon) { Shell_NotifyIconW(NIM_ADD, &tray); tray.uVersion = NOTIFYICON_VERSION_4; Shell_NotifyIconW(NIM_SETVERSION, &tray); } }
static void openMenu() {
  if (menuShown) return; tell(0, "tray"); HMENU roots[4] = {CreatePopupMenu()}; int depth = 0; size_t a = 0;
  while (a < menu.size()) {
    size_t b = menu.find(L'\n', a); if (b == wstring::npos) b = menu.size(); wstring line = menu.substr(a, b - a); a = b + 1;
    size_t t1 = line.find(L'\t'), t2 = line.find(L'\t', t1 + 1), t3 = line.find(L'\t', t2 + 1); if (t3 == wstring::npos) continue;
    int id = _wtoi(line.c_str()); depth = min(3, _wtoi(line.c_str() + t1 + 1)); wstring f = line.substr(t2 + 1, t3 - t2 - 1), text = line.substr(t3 + 1);
    if (f.find(L's') != wstring::npos) { AppendMenuW(roots[depth], MF_SEPARATOR, 0, 0); continue; }
    UINT flags = MF_STRING | (f.find(L'g') != wstring::npos ? MF_GRAYED : 0) | (f.find(L'c') != wstring::npos ? MF_CHECKED : 0);
    if (f.find(L'm') != wstring::npos && depth < 3) { HMENU sub = roots[depth + 1] = CreatePopupMenu(); AppendMenuW(roots[depth], flags | MF_POPUP, (UINT_PTR)sub, text.c_str()); }
    else AppendMenuW(roots[depth], flags, id, text.c_str());
  }
  POINT p; GetCursorPos(&p); SetForegroundWindow(app); menuShown = 1; int got;
  { Beat beat; got = TrackPopupMenu(roots[0], TPM_RETURNCMD | TPM_NONOTIFY | TPM_BOTTOMALIGN | TPM_RIGHTALIGN, p.x, p.y, 0, app, 0); }
  menuShown = 0; PostMessageW(app, WM_NULL, 0, 0); DestroyMenu(roots[0]); if (got) tell(0, "menu", std::to_string(got));
}
static std::vector<std::pair<DWORD, string>> heard;
static LRESULT CALLBACK appProc(HWND h, UINT m, WPARAM w, LPARAM l) {
  // 명령이 보낸 말은 받아만 두고 나온 뒤에 한다. 보낸 쪽이 기다리는 동안에는 웹 화면을 만들 수 없다
  if (m == WM_COPYDATA) { auto c = (COPYDATASTRUCT*)l; if (c->dwData != 0x44594E59 || c->cbData > 256) return 0; heard.push_back({(DWORD)w, string((char*)c->lpData, c->cbData)}); PostMessageW(h, WM_APP + 2, 0, 0); return 1; }
  if (m == WM_APP + 2) { while (!heard.empty()) { auto e = heard.front(); heard.erase(heard.begin()); PostThreadMessageW(e.first, WM_APP + 3, tell(0, "signal", e.second) ? 1 : 0, 0); } return 0; }
  if (m == WM_APP + 1) { UINT e = LOWORD(l); if (e == WM_CONTEXTMENU || e == NIN_SELECT || e == NIN_KEYSELECT) openMenu(); return 0; }
  if (m == taskbar && taskbar) { addTray(); return 0; }
  if (m == WM_TIMER) { tell(0, "beat"); return 0; }
  if (m == WM_DISPLAYCHANGE || (m == WM_SETTINGCHANGE && w == SPI_SETWORKAREA) || m == WM_DPICHANGED) { tell(0, "screens"); return 0; }
  if (m == WM_SETTINGCHANGE && l && !wcscmp((LPCWSTR)l, L"ImmersiveColorSet")) { tell(0, "theme"); return 0; }
  if (m == WM_QUERYENDSESSION) return TRUE;
  if (m == WM_ENDSESSION && w) { tell(0, "end"); return 0; }
  return DefWindowProcW(h, m, w, l);
}

extern "C" {
int32_t host_init(const char* cls, const char* dir, const char* loader, host_on f) {
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2); OleInitialize(0); on = f; data = u16(dir);
  HINSTANCE me = GetModuleHandleW(0); wstring name = u16(cls); HICON big = (HICON)LoadImageW(me, MAKEINTRESOURCEW(1), IMAGE_ICON, 0, 0, LR_DEFAULTSIZE | LR_SHARED);
  WNDCLASSW c = {}; c.hInstance = me; c.hIcon = big; c.hCursor = LoadCursorW(0, (LPCWSTR)IDC_ARROW);
  c.lpfnWndProc = appProc; c.lpszClassName = name.c_str(); RegisterClassW(&c);
  c.lpfnWndProc = cardProc; c.lpszClassName = CARD; RegisterClassW(&c);
  c.lpfnWndProc = paneProc; c.lpszClassName = PANE; RegisterClassW(&c);
  c.lpfnWndProc = DefWindowProcW; c.lpszClassName = DIM; c.hbrBackground = CreateSolidBrush(RGB(13, 20, 23)); RegisterClassW(&c);
  taskbar = RegisterWindowMessageW(L"TaskbarCreated");
  app = CreateWindowExW(WS_EX_TOOLWINDOW, name.c_str(), L"Dynyamic", WS_POPUP, 0, 0, 0, 0, 0, 0, me, 0); if (!app) return 0;
  HMODULE lib = LoadLibraryW(u16(loader).c_str()); if (!lib) return 0;
  typedef HRESULT(STDAPICALLTYPE * Make)(PCWSTR, PCWSTR, ICoreWebView2EnvironmentOptions*, ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler*);
  auto make = (Make)(void*)GetProcAddress(lib, "CreateCoreWebView2EnvironmentWithOptions"); if (!make) return 0;
  HRESULT hr = make(0, data.c_str(), &opts, new CB<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler, HRESULT, ICoreWebView2Environment*>([](HRESULT r, ICoreWebView2Environment* e) {
    if (FAILED(r) || !e) { tell(0, "noweb"); return r; } e->AddRef(); env = e; for (auto& w : wins) if (w.second->kind != 2) attach(w.second); return S_OK; }));
  return SUCCEEDED(hr) ? 1 : 0;
}
void host_step(double wait) {
  MSG m; DWORD ms = wait <= 0 ? 0 : (DWORD)min(wait * 1000, 60000.0);
  if (ms) MsgWaitForMultipleObjectsEx(0, 0, ms, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
  while (PeekMessageW(&m, 0, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageW(&m); }
}
int32_t host_send(const char* cls, const char* what) {
  HWND h = FindWindowW(u16(cls).c_str(), 0); if (!h) return -1; MSG m; PeekMessageW(&m, 0, WM_USER, WM_USER, PM_NOREMOVE);
  COPYDATASTRUCT c = {0x44594E59, (DWORD)strlen(what), (void*)what}; DWORD_PTR r = 0; DWORD pid = 0; GetWindowThreadProcessId(h, &pid); AllowSetForegroundWindow(pid);
  // 앱이 켜져 있으면 넉넉히 기다린다. 컴퓨터가 바쁘면 3초를 넘겨 답하고, 그러면 한 일을 못 했다고 말하게 된다
  ULONGLONG end = GetTickCount64() + 12000;
  if (!SendMessageTimeoutW(h, WM_COPYDATA, (WPARAM)GetCurrentThreadId(), (LPARAM)&c, SMTO_ABORTIFHUNG, 12000, &r) || r != 1) return -1;
  while (GetTickCount64() < end) { if (PeekMessageW(&m, (HWND)-1, WM_APP + 3, WM_APP + 3, PM_REMOVE)) return (int)m.wParam; MsgWaitForMultipleObjects(0, 0, FALSE, 20, QS_ALLPOSTMESSAGE); }
  return -1;
}

int32_t host_screens(double* out, int32_t most) {
  struct S { std::vector<double> v; } s;
  EnumDisplayMonitors(0, 0, [](HMONITOR m, HDC, LPRECT r, LPARAM p) -> BOOL {
    UINT x = 96, y = 96; GetDpiForMonitor(m, MDT_EFFECTIVE_DPI, &x, &y); MONITORINFO i = {sizeof i}; GetMonitorInfoW(m, &i); auto& v = ((S*)p)->v; auto& a = i.rcMonitor;
    std::vector<double> one = {(double)a.left, (double)a.top, (double)(a.right - a.left), (double)(a.bottom - a.top), x / 96.0};
    v.insert(i.dwFlags & MONITORINFOF_PRIMARY ? v.begin() : v.end(), one.begin(), one.end()); return TRUE; }, (LPARAM)&s);
  int n = min((int)s.v.size() / 5, most); std::copy(s.v.begin(), s.v.begin() + n * 5, out); return n;
}
void host_mouse(double* xy) { POINT p = {}; GetCursorPos(&p); xy[0] = p.x; xy[1] = p.y; }
int32_t host_busy(double x, double y) {
  HWND f = GetForegroundWindow(); if (!f || of(f)) return 0; wchar_t c[64] = {}; GetClassNameW(f, c, 64); if (!wcscmp(c, L"Progman") || !wcscmp(c, L"WorkerW")) return 0;
  RECT r; GetWindowRect(f, &r); HMONITOR here = MonitorFromPoint({(LONG)x, (LONG)y}, MONITOR_DEFAULTTONEAREST); if (MonitorFromWindow(f, MONITOR_DEFAULTTOPRIMARY) != here) return 0;
  MONITORINFO m = {sizeof m}; GetMonitorInfoW(here, &m); auto& a = m.rcMonitor;
  return r.left <= a.left && r.top <= a.top && r.right >= a.right && r.bottom >= a.bottom && !(IsZoomed(f) && (GetWindowLongW(f, GWL_STYLE) & WS_CAPTION) == WS_CAPTION);
}

int32_t host_card(double x, double y, double w, double k, const char* script) {
  Win* n = new Win; n->id = ++last; n->mx = x; n->y = y; n->mw = w; n->k = k; n->script = u16(script);
  n->h = CreateWindowExW(WS_EX_TOPMOST | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_NOREDIRECTIONBITMAP, CARD, L"Dynyamic", WS_POPUP | WS_CLIPCHILDREN, (int)(x + w / 2), (int)y, 10, 10, 0, 0, GetModuleHandleW(0), 0);
  if (!n->h) { delete n; return 0; } wins[n->id] = n; attach(n); return n->id;
}
void host_card_size(int32_t id, double w, double h) {
  Win* n = at(id); if (!n) return; int pw = (int)(w * n->k + .5), ph = (int)(h * n->k + .5);
  SetWindowPos(n->h, HWND_TOPMOST, (int)(n->mx + (n->mw - pw) / 2), (int)n->y, pw, ph, SWP_NOACTIVATE); fit(n);
}
void host_visible(int32_t id, int32_t yes) {
  Win* n = at(id); if (!n) return; n->shown = yes != 0; if (n->ctl) n->ctl->put_IsVisible(yes); ShowWindow(n->h, yes ? SW_SHOWNOACTIVATE : SW_HIDE);
}
void host_through(int32_t id, int32_t yes) { if (Win* n = at(id)) EnableWindow(n->h, !yes); }
void host_js(int32_t id, const char* code) { Win* n = at(id); if (n && n->web) n->web->ExecuteScript(u16(code).c_str(), 0); }
void host_nav(int32_t id, const char* url) { if (Win* n = at(id)) { n->url = u16(url); go(n); } }
void host_rect(int32_t id, double* out) { RECT r = {}; if (Win* n = at(id)) { WINDOWPLACEMENT p = {sizeof p}; GetWindowRect(n->h, &r); if (n->kind == 1 && (IsIconic(n->h) || IsZoomed(n->h)) && GetWindowPlacement(n->h, &p)) r = p.rcNormalPosition; } out[0] = r.left; out[1] = r.top; out[2] = r.right - r.left; out[3] = r.bottom - r.top; }
void host_free(int32_t id) {
  Win* n = at(id); if (!n) return; wins.erase(id); if (n->ctl) { n->ctl->Close(); n->ctl->Release(); } if (n->web) n->web->Release(); DestroyWindow(n->h); delete n;
}
static void CALLBACK darken(HWND h, UINT, UINT_PTR, DWORD) {   // 0.25초에 걸쳐 어두워진다(맥과 같다)
  LONG_PTR a = GetWindowLongPtrW(h, GWLP_USERDATA) + 9; if (a >= 140) { a = 140; KillTimer(h, 1); }
  SetWindowLongPtrW(h, GWLP_USERDATA, a); SetLayeredWindowAttributes(h, 0, (BYTE)a, LWA_ALPHA);
}
int32_t host_dim(double x, double y, double w, double h, int32_t now) {
  Win* n = new Win; n->id = ++last; n->kind = 2; n->h = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, DIM, L"", WS_POPUP, (int)x, (int)y, (int)w, (int)h, 0, 0, GetModuleHandleW(0), 0);
  if (!n->h) { delete n; return 0; } SetLayeredWindowAttributes(n->h, 0, now ? 140 : 0, LWA_ALPHA); if (!now) SetTimer(n->h, 1, 16, darken); wins[n->id] = n;
  ShowWindow(n->h, SW_SHOWNOACTIVATE); for (auto& c : wins) if (c.second->kind == 0) SetWindowPos(c.second->h, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE); return n->id;
}
int32_t host_window(const char* title, const char* script, double x, double y, double w, double h, double minw, double minh) {
  Win* n = new Win; n->id = ++last; n->kind = 1; n->minw = minw; n->minh = minh; n->script = u16(script) + L"\n" + bar;
  n->h = CreateWindowExW(0, PANE, u16(title).c_str(), WS_OVERLAPPEDWINDOW | WS_CLIPCHILDREN, CW_USEDEFAULT, CW_USEDEFAULT, 100, 100, 0, 0, GetModuleHandleW(0), 0);
  if (!n->h) { delete n; return 0; } wins[n->id] = n;
  RECT want = {(LONG)x, (LONG)y, (LONG)(x + w), (LONG)(y + h)};
  if (w <= 0 || !MonitorFromRect(&want, MONITOR_DEFAULTTONULL)) {   // 처음이거나 그 모니터가 없어졌으면 가운데. 안쪽 1014는 되어야 창 단추가 미리보기(최대 560)에 걸치지 않는다
    MONITORINFO m = {sizeof m}; POINT p; GetCursorPos(&p); GetMonitorInfoW(MonitorFromPoint(p, MONITOR_DEFAULTTOPRIMARY), &m); auto& a = m.rcWork;
    SetWindowPos(n->h, 0, a.left, a.top, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE); double k = scaleOf(n->h); LONG pw = min(LONG(1036 * k), a.right - a.left), ph = min(LONG(648 * k), a.bottom - a.top);
    want = {a.left + (a.right - a.left - pw) / 2, a.top + (a.bottom - a.top - ph) / 2, 0, 0}; want.right = want.left + pw; want.bottom = want.top + ph;
  }
  SetWindowPos(n->h, 0, want.left, want.top, want.right - want.left, want.bottom - want.top, SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
  attach(n); return n->id;
}
// 가린 창은 화면에 없지만 그리기는 한다
void host_cloak(int32_t id, int32_t yes) { Win* n = at(id); BOOL b = yes != 0; if (n) DwmSetWindowAttribute(n->h, DWMWA_CLOAK, &b, sizeof b); }
void host_front(int32_t id) {
  Win* n = at(id); if (!n) return; n->shown = true; if (n->ctl) n->ctl->put_IsVisible(TRUE); ShowWindow(n->h, IsIconic(n->h) ? SW_RESTORE : SW_SHOW); SetForegroundWindow(n->h);
  // 방금 켜진 앱은 앞으로 나설 권한이 없을 때가 있다. 그러면 다른 창 뒤에 열려 못 보므로 맨 위로만 올린다
  if (GetForegroundWindow() != n->h) for (HWND to : {HWND_TOPMOST, HWND_NOTOPMOST}) SetWindowPos(n->h, to, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}

// 메뉴 막대 그림(Island.swift의 menuMark)과 같은 100칸 그림. 작업 표시줄의 밝기에 맞춰 희거나 검다
static HICON mark(int look) {
  static ULONG_PTR token; if (!token) { Gdiplus::GdiplusStartupInput in; Gdiplus::GdiplusStartup(&token, &in, 0); }
  DWORD light = 0, cb = 4; RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", L"SystemUsesLightTheme", RRF_RT_REG_DWORD, 0, &light, &cb);
  int px = GetSystemMetricsForDpi(SM_CXSMICON, GetDpiForSystem()); using namespace Gdiplus; Bitmap b(px, px, PixelFormat32bppARGB); Graphics g(&b); g.SetSmoothingMode(SmoothingModeAntiAlias); g.SetPixelOffsetMode(PixelOffsetModeHalf); g.ScaleTransform(px / 100.f, px / 100.f);
  Color c = look == 2 ? Color(255, 255, 69, 58) : light ? Color(255, 0, 0, 0) : Color(255, 255, 255, 255); SolidBrush fill(c); Pen ring(c, 9.5f), hand(c, 8.5f); hand.SetLineCap(LineCapRound, LineCapRound, DashCapRound); hand.SetLineJoin(LineJoinRound);
  for (int m = 0; m < 2; m++) { auto X = [m](float x) { return m ? 100 - x : x; }; GraphicsPath p; p.AddBezier(X(20), 44.f, X(14), 26.f, X(13), 12.f, X(19), 8.f); p.AddBezier(X(19), 8.f, X(27), 6.f, X(38), 14.f, X(46), 23.f); p.CloseFigure(); g.FillPath(&fill, &p); }
  g.DrawEllipse(&ring, 16.f, 22.f, 68.f, 68.f);
  if (look == 1) g.DrawLine(&hand, 28.f, 34.f, 72.f, 78.f); else { PointF p[3] = {{50, 39}, {50, 57}, {62, 64}}; g.DrawLines(&hand, p, 3); }
  HICON h = 0; b.GetHICON(&h); return h;
}
void host_tray(const char* tip, int32_t look) {
  if (look < 0) { if (tray.hWnd) Shell_NotifyIconW(NIM_DELETE, &tray); return; }
  bool first = !tray.hWnd; HICON old = icon; icon = mark(look); tray.hWnd = app; tray.uID = 1; tray.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP; tray.uCallbackMessage = WM_APP + 1; tray.hIcon = icon;
  wstring t = u16(tip); wcsncpy(tray.szTip, t.c_str(), 127); tray.szTip[127] = 0; if (first) addTray(); else Shell_NotifyIconW(NIM_MODIFY, &tray); if (old) DestroyIcon(old);
}
void host_menu(const char* lines) { menu = u16(lines); }
void host_toast(const char* title, const char* body) {
  if (!tray.hWnd) return; NOTIFYICONDATAW n = tray; n.uFlags = NIF_INFO; n.dwInfoFlags = NIIF_USER | NIIF_LARGE_ICON | NIIF_NOSOUND; n.hBalloonIcon = (HICON)LoadImageW(GetModuleHandleW(0), MAKEINTRESOURCEW(1), IMAGE_ICON, 0, 0, LR_DEFAULTSIZE | LR_SHARED);
  if (!n.hBalloonIcon) n.dwInfoFlags = NIIF_NONE | NIIF_NOSOUND; wcsncpy(n.szInfoTitle, u16(title).c_str(), 63); wcsncpy(n.szInfo, u16(body).c_str(), 255); Shell_NotifyIconW(NIM_MODIFY, &n);
}

// 소리: 어떤 형식이든 PCM으로 풀어 한 번에 낸다
static HWAVEOUT out; static WAVEHDR head; static std::vector<BYTE> pcm; static double perSec = 1;
static IMFSourceReader* reader(const char* path) { static bool ready = SUCCEEDED(MFStartup(MF_VERSION)); IMFSourceReader* r = 0; if (!ready || FAILED(MFCreateSourceReaderFromURL(u16(path).c_str(), 0, &r))) return 0; return r; }
double host_duration(const char* path) {
  IMFSourceReader* r = reader(path); if (!r) return 0; IMFMediaType* t = 0; bool sound = SUCCEEDED(r->GetNativeMediaType(MF_SOURCE_READER_FIRST_AUDIO_STREAM, 0, &t)); if (t) t->Release();
  PROPVARIANT v; PropVariantInit(&v); double sec = sound && SUCCEEDED(r->GetPresentationAttribute(MF_SOURCE_READER_MEDIASOURCE, MF_PD_DURATION, &v)) ? v.uhVal.QuadPart / 1e7 : 0; PropVariantClear(&v); r->Release(); return sec;
}
void host_stop(void) { if (out) { waveOutReset(out); waveOutUnprepareHeader(out, &head, sizeof head); waveOutClose(out); out = 0; } }
int32_t host_play(const char* path) {
  host_stop(); IMFSourceReader* r = reader(path); if (!r) return 0; pcm.clear(); WAVEFORMATEX* wf = 0; UINT32 cb = 0; const DWORD S = MF_SOURCE_READER_FIRST_AUDIO_STREAM; IMFMediaType *t = 0, *c = 0; MFCreateMediaType(&t); t->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio); t->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
  r->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE); r->SetStreamSelection(S, TRUE); HRESULT hr = r->SetCurrentMediaType(S, 0, t); if (SUCCEEDED(hr)) hr = r->GetCurrentMediaType(S, &c); if (SUCCEEDED(hr)) hr = MFCreateWaveFormatExFromMFMediaType(c, &wf, &cb);
  while (SUCCEEDED(hr) && pcm.size() < (size_t)wf->nAvgBytesPerSec * 61) {   // 넣을 수 있는 소리는 60초까지다
    DWORD fl = 0; IMFSample* s = 0; hr = r->ReadSample(S, 0, 0, &fl, 0, &s);
    if (s) { IMFMediaBuffer* b = 0; if (SUCCEEDED(s->ConvertToContiguousBuffer(&b))) { BYTE* p; DWORD n; if (SUCCEEDED(b->Lock(&p, 0, &n))) { pcm.insert(pcm.end(), p, p + n); b->Unlock(); } b->Release(); } s->Release(); }
    if (fl & MF_SOURCE_READERF_ENDOFSTREAM) break;
  }
  bool ok = false; if (wf && !pcm.empty() && waveOutOpen(&out, WAVE_MAPPER, wf, 0, 0, CALLBACK_NULL) == MMSYSERR_NOERROR) {
    perSec = wf->nAvgBytesPerSec; head = {}; head.lpData = (LPSTR)pcm.data(); head.dwBufferLength = (DWORD)pcm.size(); ok = !waveOutPrepareHeader(out, &head, sizeof head) && !waveOutWrite(out, &head, sizeof head); if (!ok) host_stop();
  } else out = 0;
  if (wf) CoTaskMemFree(wf); if (c) c->Release(); t->Release(); r->Release(); return ok;
}
double host_position(void) { if (!out || head.dwFlags & WHDR_DONE) return -1; MMTIME t = {}; t.wType = TIME_BYTES; waveOutGetPosition(out, &t, sizeof t); return t.wType == TIME_BYTES ? t.u.cb / perSec : 0; }
void host_beep(void) { MessageBeep(MB_ICONASTERISK); }

static int put(const wstring& s, char* to, int cap) { string u = u8(s.c_str()); if ((int)u.size() >= cap) return 0; memcpy(to, u.c_str(), u.size() + 1); return 1; }
int32_t host_pick(int32_t id, const char* title, const char* types, char* to, int32_t cap) {
  wchar_t path[32768] = {}; wstring ty = u16(types), f = ty + wstring(1, 0) + ty + wstring(2, 0), t = u16(title); OPENFILENAMEW o = {sizeof o}; Win* n = at(id);
  o.hwndOwner = n ? n->h : 0; o.lpstrFilter = f.c_str(); o.lpstrFile = path; o.nMaxFile = 32768; o.lpstrTitle = t.c_str(); o.Flags = OFN_FILEMUSTEXIST | OFN_HIDEREADONLY | OFN_NOCHANGEDIR | OFN_EXPLORER; Beat beat; return GetOpenFileNameW(&o) ? put(path, to, cap) : 0;
}
int32_t host_copy(const char* text) {
  wstring t = u16(text); HGLOBAL g = GlobalAlloc(GMEM_MOVEABLE, (t.size() + 1) * 2); if (!g) return 0; memcpy(GlobalLock(g), t.c_str(), (t.size() + 1) * 2); GlobalUnlock(g);
  for (int i = 0; i < 10; i++) { if (OpenClipboard(app)) { EmptyClipboard(); bool ok = SetClipboardData(CF_UNICODETEXT, g); CloseClipboard(); if (!ok) GlobalFree(g); return ok; } Sleep(20); } GlobalFree(g); return 0;
}
int32_t host_open(const char* url) {
  bool com = SUCCEEDED(CoInitializeEx(0, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE)); std::wstring u = u16(url);
  SHELLEXECUTEINFOW e = {sizeof e}; e.fMask = SEE_MASK_NOASYNC; e.lpVerb = L"open"; e.lpFile = u.c_str(); e.nShow = SW_SHOWNORMAL;
  BOOL ok = ShellExecuteExW(&e); if (com) CoUninitialize(); return ok;
}
int32_t host_recycle(const char* path) { wstring p = u16(path); for (auto& c : p) if (c == L'/') c = L'\\'; p += wstring(1, 0); SHFILEOPSTRUCTW f = {}; f.wFunc = FO_DELETE; f.pFrom = p.c_str(); f.fFlags = FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_NOERRORUI | FOF_SILENT; return !SHFileOperationW(&f) && !f.fAnyOperationsAborted; }
int64_t host_lock(const char* path) { HANDLE h = CreateFileW(u16(path).c_str(), GENERIC_READ | GENERIC_WRITE, 0, 0, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0); return h == INVALID_HANDLE_VALUE ? 0 : (int64_t)h; }
// 남이 잠갔는가. 잠근 파일은 Swift의 fileExists가 없다고 답해 여기서 본다
int32_t host_locked(const char* path) { HANDLE h = CreateFileW(u16(path).c_str(), GENERIC_READ, 0, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0); if (h != INVALID_HANDLE_VALUE) { CloseHandle(h); return 0; } return GetLastError() == ERROR_SHARING_VIOLATION; }
void host_unlock(int64_t h) { if (h) CloseHandle((HANDLE)h); }
int32_t host_reg_get(const char* key, const char* name, char* to, int32_t cap) {
  std::vector<wchar_t> b(32768); DWORD n = (DWORD)(b.size() * 2); LSTATUS s = RegGetValueW(HKEY_CURRENT_USER, u16(key).c_str(), u16(name).c_str(), RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ | RRF_NOEXPAND, 0, b.data(), &n);
  return s == ERROR_FILE_NOT_FOUND || s == ERROR_PATH_NOT_FOUND ? 0 : s == ERROR_SUCCESS && put(b.data(), to, cap) ? 1 : -1;
}
int32_t host_reg_set(const char* key, const char* name, const char* value, int32_t expand) {
  if (!*value) { LSTATUS s = RegDeleteKeyValueW(HKEY_CURRENT_USER, u16(key).c_str(), u16(name).c_str()); return s == ERROR_SUCCESS || s == ERROR_FILE_NOT_FOUND || s == ERROR_PATH_NOT_FOUND; }
  wstring v = u16(value); return RegSetKeyValueW(HKEY_CURRENT_USER, u16(key).c_str(), u16(name).c_str(), expand ? REG_EXPAND_SZ : REG_SZ, v.c_str(), (DWORD)(v.size() + 1) * 2) == ERROR_SUCCESS;
}
int32_t host_reg_off(const char* key, const char* name) { BYTE b[64] = {}; DWORD n = sizeof b; return RegGetValueW(HKEY_CURRENT_USER, u16(key).c_str(), u16(name).c_str(), RRF_RT_REG_BINARY, 0, b, &n) == ERROR_SUCCESS && n && (b[0] & 1); }
void host_env_changed(void) { DWORD_PTR r; SendMessageTimeoutW(HWND_BROADCAST, WM_SETTINGCHANGE, 0, (LPARAM)L"Environment", SMTO_ABORTIFHUNG, 1000, &r); }
// 지금 시간대의 이름(Asia/Tokyo). 윈도우의 Swift는 「Tokyo Standard Time」을 알아보지 못해 런던 시각으로 읽는다.
// 서머타임을 꺼 두었거나 표에 없는 시간대는 시차만 넘긴다
int32_t host_zone(char* to, int32_t cap) {
  static DYNAMIC_TIME_ZONE_INFORMATION was; static DWORD state = 99; static wchar_t id[64];
  DYNAMIC_TIME_ZONE_INFORMATION z = {}; DWORD s = GetDynamicTimeZoneInformation(&z);
  if (s != state || memcmp(&z, &was, sizeof z)) {
    was = z; state = s; *id = 0; UErrorCode e = U_ZERO_ERROR;
    if (!z.DynamicDaylightTimeDisabled) ucal_getTimeZoneIDForWindowsID((const UChar*)z.TimeZoneKeyName, -1, nullptr, (UChar*)id, 64, &e);
    if (!*id || U_FAILURE(e)) { LONG m = -(z.Bias + (s == TIME_ZONE_ID_DAYLIGHT ? z.DaylightBias : z.StandardBias)); swprintf(id, 64, L"GMT%c%02ld%02ld", m < 0 ? L'-' : L'+', labs(m) / 60, labs(m) % 60); }
  }
  return put(id, to, cap);
}
int32_t host_languages(char* to, int32_t cap) {   // ko-KR;en-US
  ULONG n = 0, len = 200; wchar_t b[200] = {}; if (!GetUserPreferredUILanguages(MUI_LANGUAGE_NAME, &n, b, &len)) return 0;
  for (ULONG i = 0; i + 2 < len; i++) if (!b[i]) b[i] = L';';
  return put(b, to, cap);
}
// Store에서 받은 앱은 레지스트리로 자동 실행을 걸 수 없다. 이름 「Dynyamic」은 win/store/AppxManifest.xml의 TaskId
#pragma comment(lib, "runtimeobject.lib")
extern "C++" template <class O, class R> static HRESULT finish(O* op, R* out) {
  IAsyncInfo* i = nullptr; HRESULT h = op->QueryInterface(IID_PPV_ARGS(&i)); AsyncStatus s = AsyncStatus::Started;
  if (SUCCEEDED(h)) { for (int n = 0; n < 500 && SUCCEEDED(i->get_Status(&s)) && s == AsyncStatus::Started; n++) Sleep(10); i->Release(); h = s == AsyncStatus::Completed ? op->GetResults(out) : E_FAIL; }
  op->Release(); return h;
}
int32_t host_startup(int32_t want) {
  using namespace ABI::Windows::ApplicationModel; using namespace ABI::Windows::Foundation;
  RoInitialize(RO_INIT_SINGLETHREADED);     // 이미 했으면 그대로다
  HSTRING_HEADER h1, h2; HSTRING cls, id; WindowsCreateStringReference(RuntimeClass_Windows_ApplicationModel_StartupTask, (UINT32)wcslen(RuntimeClass_Windows_ApplicationModel_StartupTask), &h1, &cls); WindowsCreateStringReference(L"Dynyamic", 8, &h2, &id);
  IStartupTaskStatics* all = nullptr; IAsyncOperation<StartupTask*>* get = nullptr; IStartupTask* task = nullptr; StartupTaskState s = StartupTaskState_Disabled; HRESULT h = RoGetActivationFactory(cls, IID_PPV_ARGS(&all));
  if (SUCCEEDED(h)) { h = all->GetAsync(id, &get); all->Release(); }
  if (SUCCEEDED(h)) h = finish(get, &task);
  if (FAILED(h) || !task) return -1;
  if (want == 0) task->Disable();
  IAsyncOperation<StartupTaskState>* ask = nullptr; if (want == 1 && SUCCEEDED(task->RequestEnableAsync(&ask))) finish(ask, &s);
  task->get_State(&s); task->Release();
  return s == StartupTaskState_Enabled || s == StartupTaskState_EnabledByPolicy ? 1 : want == 1 ? -1 : 0;
}
int32_t host_package(char* to, int32_t cap) { wchar_t b[200] = {}; UINT32 n = 200; return put(GetCurrentPackageFullName(&n, b) ? L"" : b, to, cap); }
// 따옴표와 역슬래시를 윈도우 프로그램이 읽는 규칙대로 싼다
static wstring quoted(const wstring& a) {
  if (!a.empty() && a.find_first_of(L" \t\"") == wstring::npos) return a;
  wstring r = L"\""; size_t back = 0; for (wchar_t c : a) { if (c == L'\\') { back++; continue; } r.append(c == L'"' ? back * 2 + 1 : back, L'\\'); back = 0; r += c; } r.append(back * 2, L'\\'); return r + L"\"";
}
// 콘솔 없이(DETACHED_PROCESS) 켠 PowerShell은 아무 일도 하지 않고 0으로 끝난다. 보이지 않는 콘솔을 준다
int32_t host_run(const char* exe, const char* args, const char* env, double wait) {
  wstring app = u16(exe), line = quoted(app), a = u16(args), e = u16(env); auto each = [](const wstring& t, std::function<void(wstring)> f) { for (size_t i = 0; i < t.size();) { size_t j = t.find(L'\n', i); if (j == wstring::npos) j = t.size(); f(t.substr(i, j - i)); i = j + 1; } };
  each(a, [&](wstring x) { line += L" " + quoted(x); });
  struct Less { bool operator()(const wstring& a, const wstring& b) const { return CompareStringOrdinal(a.c_str(), -1, b.c_str(), -1, TRUE) == CSTR_LESS_THAN; } }; std::map<wstring, wstring, Less> all;
  auto add = [&](wstring x) { size_t i = x.find(L'=', 1); if (i != wstring::npos) all[x.substr(0, i)] = x.substr(i + 1); };
  LPWCH was = GetEnvironmentStringsW(); for (LPWCH p = was; *p; p += wcslen(p) + 1) add(p); FreeEnvironmentStringsW(was); each(e, add);
  wstring block; for (auto& x : all) block += x.first + L"=" + x.second + wstring(1, 0); block += wstring(1, 0);
  STARTUPINFOW si = {sizeof si}; PROCESS_INFORMATION pi = {}; DWORD f = CREATE_UNICODE_ENVIRONMENT | CREATE_NO_WINDOW, away = wait > 0 ? 0 : CREATE_BREAKAWAY_FROM_JOB;
  wstring buf = line; BOOL ok = CreateProcessW(app.c_str(), &buf[0], 0, 0, FALSE, f | away, &block[0], 0, &si, &pi);
  if (!ok && away) { buf = line; ok = CreateProcessW(app.c_str(), &buf[0], 0, 0, FALSE, f, &block[0], 0, &si, &pi); }
  if (!ok) return -1; DWORD code = 0; if (wait > 0) { if (WaitForSingleObject(pi.hProcess, (DWORD)(wait * 1000)) != WAIT_OBJECT_0) { TerminateProcess(pi.hProcess, 1); code = (DWORD)-1; } else GetExitCodeProcess(pi.hProcess, &code); }
  CloseHandle(pi.hThread); CloseHandle(pi.hProcess); return (int32_t)code;
}
int32_t host_running(const char* path, int32_t kill) {
  wstring want = u16(path); for (auto& c : want) if (c == L'/') c = L'\\'; HANDLE s = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0); if (s == INVALID_HANDLE_VALUE) return 0; PROCESSENTRY32W e = {sizeof e}; int n = 0; size_t cut = want.rfind(L'\\'); wstring file = want.substr(cut == wstring::npos ? 0 : cut + 1);
  for (BOOL ok = Process32FirstW(s, &e); ok; ok = Process32NextW(s, &e)) {
    if (e.th32ProcessID == GetCurrentProcessId() || _wcsicmp(e.szExeFile, file.c_str())) continue; HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | (kill ? PROCESS_TERMINATE | SYNCHRONIZE : 0), FALSE, e.th32ProcessID); if (!h) continue;
    wchar_t b[32768]; DWORD c = 32768; if (QueryFullProcessImageNameW(h, 0, b, &c) && !_wcsicmp(b, want.c_str())) { n++; if (kill && TerminateProcess(h, 1)) WaitForSingleObject(h, 3000); } CloseHandle(h);
  }
  CloseHandle(s); return n;
}
void host_title(int32_t id, const char* text) { if (Win* n = at(id)) SetWindowTextW(n->h, u16(text).c_str()); }
int32_t host_sha256(const char* path, char* to) {
  FILE* f = _wfopen(u16(path).c_str(), L"rb"); if (!f) return 0; BCRYPT_ALG_HANDLE a = 0; BCRYPT_HASH_HANDLE h = 0; BYTE d[32], b[65536]; size_t n; bool ok = !BCryptOpenAlgorithmProvider(&a, BCRYPT_SHA256_ALGORITHM, 0, 0) && !BCryptCreateHash(a, &h, 0, 0, 0, 0, 0);
  while (ok && (n = fread(b, 1, sizeof b, f)) > 0) ok = !BCryptHashData(h, b, (ULONG)n, 0); ok = ok && !ferror(f) && !BCryptFinishHash(h, d, 32, 0); fclose(f); if (h) BCryptDestroyHash(h); if (a) BCryptCloseAlgorithmProvider(a, 0);
  if (ok) for (int i = 0; i < 32; i++) sprintf(to + i * 2, "%02x", d[i]); return ok;
}
int64_t host_ready_wait(const char* name, double wait) { static std::map<string, HANDLE> all; HANDLE& h = all[name]; if (!h) h = CreateEventW(0, TRUE, FALSE, (L"Local\\" + u16(name)).c_str()); return h && WaitForSingleObject(h, (DWORD)(wait * 1000)) == WAIT_OBJECT_0; }
void host_ready_set(const char* name) { HANDLE h = OpenEventW(EVENT_MODIFY_STATE, FALSE, (L"Local\\" + u16(name)).c_str()); if (h) { SetEvent(h); CloseHandle(h); } }
}
