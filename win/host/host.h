// 윈도우에 시키는 일. Swift는 이 함수들만 부르고 윈도우 API는 host.cpp에만 둔다.
// 글은 모두 UTF-8. 창 번호는 1부터이고 0은 앱 전체다. 모두 메인 스레드에서만 부른다
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// 윈도우가 알려 주는 일. what: msg(화면이 보낸 말) loaded crash(화면이 죽음. host_nav로 다시 연다) gone(그리는 것이 통째로 죽음. 스스로 다시 연다) drop(끌어다 놓은 파일) front(앞으로 옴) close moved
//   noweb(WebView2가 없음) theme(밝기가 바뀜, host_tray를 다시 부른다) end(윈도우가 꺼지는 중) menu(고른 줄 번호) tray(메뉴를 열기 직전) screens(모니터가 바뀜) signal(명령이 보낸 말, 1 했다·0 못 한다) beat(메뉴나 창을 붙잡고 있을 때 0.1초마다)
typedef int32_t (*host_on)(int32_t win, const char *what, const char *text);

int32_t host_init(const char *cls, const char *data, const char *loader, host_on on); // cls: 명령이 앱을 찾는 이름
void host_step(double wait);                              // 쌓인 일을 하고 새 일이 올 때까지 길어야 wait초 기다린다
int32_t host_send(const char *cls, const char *what);     // 1 했다, 0 못 한다, -1 앱이 없거나 답이 없다

int32_t host_screens(double *out, int32_t max);           // 모니터마다 x y 너비 높이(픽셀) 배율. 첫째가 주 모니터
void host_mouse(double *xy);
int32_t host_busy(double x, double y);                    // 그 자리의 모니터를 전체 화면 앱이 쓰고 있나

int32_t host_card(double x, double y, double w, double scale, const char *script);   // 모니터 위쪽 가운데에 붙는 창
void host_card_size(int32_t id, double w, double h);      // 배율을 곱하기 전 크기
void host_visible(int32_t id, int32_t on);
void host_through(int32_t id, int32_t on);                // 마우스를 받지 않는다
void host_js(int32_t id, const char *code);
void host_nav(int32_t id, const char *url);
void host_rect(int32_t id, double *out);                  // x y 너비 높이(픽셀)
void host_free(int32_t id);
int32_t host_dim(double x, double y, double w, double h, int32_t now); // 마지막 카드 뒤의 어둠. now: 서서히가 아니라 바로. host_free로 없앤다
int32_t host_window(const char *title, const char *script, double x, double y, double w, double h, double minw, double minh); // 설정 창. w가 0이면 가운데 놓는다
void host_front(int32_t id);
void host_cloak(int32_t id, int32_t yes);

void host_tray(const char *tip, int32_t look);            // 0 보통, 1 조용히, 2 곧 시작(빨강)
void host_menu(const char *lines);                        // 한 줄에 「번호\t깊이\t꾸밈\t글」. 꾸밈: g 흐리게, c 고른 것, s 줄, m 아래 메뉴가 있다(다음 줄부터 깊이+1)
void host_toast(const char *title, const char *body);     // 빈 제목이면 떠 있는 것을 거둔다

int32_t host_play(const char *path);                      // 1 울리기 시작했다
void host_stop(void);
double host_position(void);                               // 울리는 자리(초). 울리지 않으면 -1
double host_duration(const char *path);                   // 소리의 길이(초). 소리가 아니면 0
void host_beep(void);

int32_t host_pick(int32_t id, const char *title, const char *types, char *out, int32_t cap);  // 파일 고르기. types는 *.mp3;*.wav
int32_t host_copy(const char *text);
int32_t host_open(const char *url);
int32_t host_recycle(const char *path);                   // 휴지통으로
int64_t host_lock(const char *path);                      // 이 파일을 혼자 쓴다. 0이면 다른 쪽이 쓰고 있다
int32_t host_locked(const char* path);
void host_unlock(int64_t lock);
int32_t host_reg_get(const char *key, const char *name, char *out, int32_t cap);              // 이 사용자의 레지스트리. 1 있다, 0 없다, -1 읽지 못했다
int32_t host_reg_set(const char *key, const char *name, const char *value, int32_t expand);  // 빈 값이면 지운다
int32_t host_reg_off(const char *key, const char *name);  // 작업 관리자에서 「사용 안 함」으로 바꾼 것인가
void host_env_changed(void);                              // PATH가 바뀌었다고 알린다
int32_t host_zone(char* to, int32_t cap);
int32_t host_languages(char* to, int32_t cap);
int32_t host_package(char *to, int32_t cap);              // Store에서 받은 앱이면 묶음의 이름, 아니면 빈 글
int32_t host_startup(int32_t want);                       // Store에서 받은 앱을 로그인할 때 켜기. 1 켜기, 0 끄기, -1 보기만. 지금 켜져 있으면 1, 꺼져 있으면 0, 사용자나 회사가 막아 앱이 켤 수 없으면 -1
int32_t host_run(const char *exe, const char *args, const char *env, double wait);  // args와 env(이름=값)는 한 줄에 하나. wait가 0이면 따로 켜 두고 0, 아니면 끝난 값. -1 켜지 못했다
int32_t host_running(const char *path, int32_t kill);     // 이 경로의 프로그램으로 켜져 있는 수(나는 뺀다)
void host_title(int32_t id, const char *text);
int32_t host_sha256(const char *path, char *out);         // out은 65칸
int64_t host_ready_wait(const char *name, double wait);   // 앱이 다 켜졌다는 신호를 기다린다. 1 왔다
void host_ready_set(const char *name);
#ifdef __cplusplus
}
#endif
