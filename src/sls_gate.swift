import Darwin
import Foundation
import XPC

let version = "0.1.0"
let bundleID = "io.github.neonmz.slskit"
let commandsFile = "/usr/local/libexec/slskit/commands.json"

let forbiddenSymbols = [
    "SLSShowSpaces",
    "SLSHideSpaces",
    "SLSManagedDisplaySetCurrentSpace",
    "SLSSetDefaultSpace",
    "SLSSpaceCreate",
    "SLSSpaceDestroy",
    "SLSMoveManagedSpaceToDisplayIndex",
    "SLSTransactionDestroySpace",
    "SLSTransactionHideSpace",
    "SLSTransactionSetManagedDisplayCurrentSpace",
]

// Shared memory layout, kept in sync with the dispatcher source below.
let shmSize = 4096
let offReqSem = 0
let offDoneSem = 8
let offCid = 16
let offOp = 20
let offNargs = 24
let offStatus = 28
let offRet = 32
let offArgs = 40
let offFn = 296

let slsSymbols = [
    "SLSMainConnectionID",
    "CGWindowLevelForKey",
    "SLSSetWindowSubLevel",
    "SLSSetWindowLevel",
    "SLSGetWindowSubLevel",
    "SLSGetWindowLevel",
    "SLSGetWindowAlpha",
    "SLSGetWindowBounds",
    "SLSMoveWindowWithGroup",
    "SLSReassociateWindowsSpacesByGeometry",
    "SLSSetWindowAlpha",
    "SLSSetWindowOpacity",
    "SLSSetWindowResolution",
    "SLSSetWindowBackgroundBlurRadiusStyle",
    "SLSSetWindowTags",
    "SLSClearWindowTags",
    "SLSOrderWindow",
    "SLSTransactionCreate",
    "SLSTransactionOrderWindowGroup",
    "SLSTransactionSetWindowSystemAlpha",
    "SLSTransactionCommit",
    "SLSMoveWindowsToManagedSpace",
]

let libcSymbols = [
    "sem_wait",
    "sem_post",
    "objc_getClass",
    "sel_registerName",
    "objc_msgSend",
    "objc_msgSend",
    "objc_autoreleasePoolPush",
    "objc_autoreleasePoolPop",
]

let dispatcherArm64e = #"struct SlsShm { void *req_sem; void *done_sem; int cid; int op; int nargs; int status; long long ret; unsigned long long args[32]; unsigned long long f_main_conn; unsigned long long f_level_for_key; unsigned long long f_set_sublevel; unsigned long long f_set_level; unsigned long long f_get_sublevel; unsigned long long f_get_level; unsigned long long f_get_alpha; unsigned long long f_get_bounds; unsigned long long f_move_with_group; unsigned long long f_reassoc; unsigned long long f_set_alpha; unsigned long long f_set_opaque; unsigned long long f_set_resolution; unsigned long long f_set_blur; unsigned long long f_set_tags; unsigned long long f_clear_tags; unsigned long long f_order_window; unsigned long long f_tx_create; unsigned long long f_tx_order_group; unsigned long long f_tx_set_alpha; unsigned long long f_tx_commit; unsigned long long f_move_windows_space; unsigned long long f_sem_wait; unsigned long long f_sem_post; unsigned long long f_objc_get_class; unsigned long long f_sel_register; unsigned long long f_msg_ul; unsigned long long f_msg_arr; unsigned long long f_pool_push; unsigned long long f_pool_pop; }; extern "C" double sls_dbl(unsigned long long sls_v_b) { double sls_v_d; __builtin_memcpy(&sls_v_d, &sls_v_b, 8); return sls_v_d; } extern "C" long long sls_dblbits(double sls_v_d) { long long sls_v_b; __builtin_memcpy(&sls_v_b, &sls_v_d, 8); return sls_v_b; } extern "C" void *sls_make_array(SlsShm *sls_c, int sls_n, unsigned long long *sls_wids) { if (sls_n > 64) sls_n = 64; void *sls_cls_num = ((void*(*)(const char*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_objc_get_class, 0, 0))("NSNumber"); void *sls_cls_arr = ((void*(*)(const char*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_objc_get_class, 0, 0))("NSArray"); void *sls_sel_num = ((void*(*)(const char*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_sel_register, 0, 0))("numberWithUnsignedInt:"); void *sls_sel_arr = ((void*(*)(const char*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_sel_register, 0, 0))("arrayWithObjects:count:"); void *sls_objs[64]; for (int sls_i = 0; sls_i < sls_n; ++sls_i) sls_objs[sls_i] = ((void*(*)(void*, void*, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_msg_ul, 0, 0))(sls_cls_num, sls_sel_num, (unsigned int)sls_wids[sls_i]); return ((void*(*)(void*, void*, void**, unsigned long))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_msg_arr, 0, 0))(sls_cls_arr, sls_sel_arr, sls_objs, (unsigned long)sls_n); } extern "C" void *sls_dispatcher(void *sls_arg) { SlsShm *sls_c = (SlsShm *)sls_arg; sls_c->cid = ((int(*)(void))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_main_conn, 0, 0))(); for (;;) { ((int(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_sem_wait, 0, 0))(sls_c->req_sem); int sls_op = sls_c->op; if (sls_op == 99) { sls_c->status = 0; sls_c->ret = 0; ((int(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_sem_post, 0, 0))(sls_c->done_sem); return 0; } int sls_cid = sls_c->cid; int sls_st = 0; long long sls_ret = 0; unsigned int sls_wid = (unsigned int)sls_c->args[0]; switch (sls_op) { case 1: sls_ret = ((int(*)(void))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_main_conn, 0, 0))() > 0 ? 1 : 0; break; case 2: sls_ret = ((int(*)(int, unsigned int, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_sublevel, 0, 0))(sls_cid, sls_wid, ((int(*)(int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_level_for_key, 0, 0))((int)sls_c->args[1])); break; case 3: sls_ret = ((int(*)(int, unsigned int, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_sublevel, 0, 0))(sls_cid, sls_wid, (int)sls_c->args[1]); break; case 4: sls_ret = ((int(*)(int, unsigned int, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_level, 0, 0))(sls_cid, sls_wid, ((int(*)(int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_level_for_key, 0, 0))((int)sls_c->args[1])); break; case 5: sls_ret = ((int(*)(int, unsigned int, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_level, 0, 0))(sls_cid, sls_wid, (int)sls_c->args[1]); break; case 6: sls_ret = ((int(*)(int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_get_sublevel, 0, 0))(sls_cid, sls_wid); break; case 7: { int sls_lv = 0; ((int(*)(int, unsigned int, int*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_get_level, 0, 0))(sls_cid, sls_wid, &sls_lv); sls_ret = sls_lv; break; } case 8: { float sls_a = 0; ((int(*)(int, unsigned int, float*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_get_alpha, 0, 0))(sls_cid, sls_wid, &sls_a); sls_ret = sls_dblbits((double)sls_a); break; } case 9: { struct SlsRect { double x, y, w, h; } sls_r = {0,0,0,0}; ((int(*)(int, unsigned int, void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_get_bounds, 0, 0))(sls_cid, sls_wid, &sls_r); int sls_fld = (int)sls_c->args[1]; double sls_v = sls_fld == 0 ? sls_r.x : (sls_fld == 1 ? sls_r.y : (sls_fld == 2 ? sls_r.w : sls_r.h)); sls_ret = sls_dblbits(sls_v); break; } case 10: { struct SlsPoint { double x, y; } sls_p = { sls_dbl(sls_c->args[1]), sls_dbl(sls_c->args[2]) }; int sls_e = ((int(*)(int, unsigned int, void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_move_with_group, 0, 0))(sls_cid, sls_wid, &sls_p); void *sls_pool = ((void*(*)(void))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_push, 0, 0))(); void *sls_arr = sls_make_array(sls_c, 1, &sls_c->args[0]); ((int(*)(int, void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_reassoc, 0, 0))(sls_cid, sls_arr); ((void(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_pop, 0, 0))(sls_pool); sls_ret = sls_e; break; } case 11: sls_ret = ((int(*)(int, unsigned int, float))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_alpha, 0, 0))(sls_cid, sls_wid, (float)sls_dbl(sls_c->args[1])); break; case 12: sls_ret = ((int(*)(int, unsigned int, bool))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_opaque, 0, 0))(sls_cid, sls_wid, sls_c->args[1] != 0); break; case 13: sls_ret = ((int(*)(int, unsigned int, double))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_resolution, 0, 0))(sls_cid, sls_wid, sls_dbl(sls_c->args[1])); break; case 14: sls_ret = ((int(*)(int, unsigned int, int, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_blur, 0, 0))(sls_cid, sls_wid, (int)sls_c->args[1], (int)sls_c->args[2]); break; case 15: { unsigned long long sls_t[1] = {1ULL << 11}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_tags, 0, 0))(sls_cid, sls_wid, sls_t, 64); break; } case 16: { unsigned long long sls_t[1] = {1ULL << 11}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_clear_tags, 0, 0))(sls_cid, sls_wid, sls_t, 64); break; } case 17: { unsigned long long sls_t[1] = {1ULL << 3}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_clear_tags, 0, 0))(sls_cid, sls_wid, sls_t, 64); break; } case 18: { unsigned long long sls_t[1] = {1ULL << 3}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_set_tags, 0, 0))(sls_cid, sls_wid, sls_t, 64); break; } case 19: sls_ret = ((int(*)(int, unsigned int, int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_order_window, 0, 0))(sls_cid, sls_wid, (int)sls_c->args[1], (unsigned int)sls_c->args[2]); break; case 20: sls_ret = ((int(*)(int, unsigned int, int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_order_window, 0, 0))(sls_cid, sls_wid, 1, 0); break; case 21: { void *sls_tx = ((void*(*)(int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_create, 0, 0))(sls_cid); for (int sls_i = 0; sls_i < sls_c->nargs; ++sls_i) ((int(*)(void*, unsigned int, int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_order_group, 0, 0))(sls_tx, (unsigned int)sls_c->args[sls_i], 1, 0); ((void(*)(void*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_commit, 0, 0))(sls_tx, 0); sls_ret = 0; break; } case 22: { unsigned int sls_proxy = (unsigned int)sls_c->args[1]; void *sls_tx = ((void*(*)(int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_create, 0, 0))(sls_cid); ((int(*)(void*, unsigned int, int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_order_group, 0, 0))(sls_tx, sls_proxy, 1, sls_wid); ((int(*)(void*, unsigned int, float))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_set_alpha, 0, 0))(sls_tx, sls_wid, 0.0f); ((void(*)(void*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_commit, 0, 0))(sls_tx, 0); sls_ret = 0; break; } case 23: { unsigned int sls_proxy = (unsigned int)sls_c->args[1]; void *sls_tx = ((void*(*)(int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_create, 0, 0))(sls_cid); ((int(*)(void*, unsigned int, float))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_set_alpha, 0, 0))(sls_tx, sls_wid, 1.0f); ((int(*)(void*, unsigned int, int, unsigned int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_order_group, 0, 0))(sls_tx, sls_proxy, 0, sls_wid); ((void(*)(void*, int))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_tx_commit, 0, 0))(sls_tx, 0); sls_ret = 0; break; } case 24: { void *sls_pool = ((void*(*)(void))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_push, 0, 0))(); void *sls_arr = sls_make_array(sls_c, 1, &sls_c->args[0]); ((int(*)(int, void*, unsigned long long))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_move_windows_space, 0, 0))(sls_cid, sls_arr, (unsigned long long)sls_c->args[1]); ((void(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_pop, 0, 0))(sls_pool); sls_ret = 0; break; } case 25: { void *sls_pool = ((void*(*)(void))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_push, 0, 0))(); void *sls_arr = sls_make_array(sls_c, sls_c->nargs - 1, &sls_c->args[1]); ((int(*)(int, void*, unsigned long long))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_move_windows_space, 0, 0))(sls_cid, sls_arr, (unsigned long long)sls_c->args[0]); ((void(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_pool_pop, 0, 0))(sls_pool); sls_ret = 0; break; } default: sls_st = 1; sls_ret = 0; break; } sls_c->ret = sls_ret; sls_c->status = sls_st; ((int(*)(void*))__builtin_ptrauth_sign_unauthenticated((void*)sls_c->f_sem_post, 0, 0))(sls_c->done_sem); } }"#
let dispatcherArm64 = #"struct SlsShm { void *req_sem; void *done_sem; int cid; int op; int nargs; int status; long long ret; unsigned long long args[32]; unsigned long long f_main_conn; unsigned long long f_level_for_key; unsigned long long f_set_sublevel; unsigned long long f_set_level; unsigned long long f_get_sublevel; unsigned long long f_get_level; unsigned long long f_get_alpha; unsigned long long f_get_bounds; unsigned long long f_move_with_group; unsigned long long f_reassoc; unsigned long long f_set_alpha; unsigned long long f_set_opaque; unsigned long long f_set_resolution; unsigned long long f_set_blur; unsigned long long f_set_tags; unsigned long long f_clear_tags; unsigned long long f_order_window; unsigned long long f_tx_create; unsigned long long f_tx_order_group; unsigned long long f_tx_set_alpha; unsigned long long f_tx_commit; unsigned long long f_move_windows_space; unsigned long long f_sem_wait; unsigned long long f_sem_post; unsigned long long f_objc_get_class; unsigned long long f_sel_register; unsigned long long f_msg_ul; unsigned long long f_msg_arr; unsigned long long f_pool_push; unsigned long long f_pool_pop; }; extern "C" double sls_dbl(unsigned long long sls_v_b) { double sls_v_d; __builtin_memcpy(&sls_v_d, &sls_v_b, 8); return sls_v_d; } extern "C" long long sls_dblbits(double sls_v_d) { long long sls_v_b; __builtin_memcpy(&sls_v_b, &sls_v_d, 8); return sls_v_b; } extern "C" void *sls_make_array(SlsShm *sls_c, int sls_n, unsigned long long *sls_wids) { if (sls_n > 64) sls_n = 64; void *sls_cls_num = ((void*(*)(const char*))sls_c->f_objc_get_class)("NSNumber"); void *sls_cls_arr = ((void*(*)(const char*))sls_c->f_objc_get_class)("NSArray"); void *sls_sel_num = ((void*(*)(const char*))sls_c->f_sel_register)("numberWithUnsignedInt:"); void *sls_sel_arr = ((void*(*)(const char*))sls_c->f_sel_register)("arrayWithObjects:count:"); void *sls_objs[64]; for (int sls_i = 0; sls_i < sls_n; ++sls_i) sls_objs[sls_i] = ((void*(*)(void*, void*, unsigned int))sls_c->f_msg_ul)(sls_cls_num, sls_sel_num, (unsigned int)sls_wids[sls_i]); return ((void*(*)(void*, void*, void**, unsigned long))sls_c->f_msg_arr)(sls_cls_arr, sls_sel_arr, sls_objs, (unsigned long)sls_n); } extern "C" void *sls_dispatcher(void *sls_arg) { SlsShm *sls_c = (SlsShm *)sls_arg; sls_c->cid = ((int(*)(void))sls_c->f_main_conn)(); for (;;) { ((int(*)(void*))sls_c->f_sem_wait)(sls_c->req_sem); int sls_op = sls_c->op; if (sls_op == 99) { sls_c->status = 0; sls_c->ret = 0; ((int(*)(void*))sls_c->f_sem_post)(sls_c->done_sem); return 0; } int sls_cid = sls_c->cid; int sls_st = 0; long long sls_ret = 0; unsigned int sls_wid = (unsigned int)sls_c->args[0]; switch (sls_op) { case 1: sls_ret = ((int(*)(void))sls_c->f_main_conn)() > 0 ? 1 : 0; break; case 2: sls_ret = ((int(*)(int, unsigned int, int))sls_c->f_set_sublevel)(sls_cid, sls_wid, ((int(*)(int))sls_c->f_level_for_key)((int)sls_c->args[1])); break; case 3: sls_ret = ((int(*)(int, unsigned int, int))sls_c->f_set_sublevel)(sls_cid, sls_wid, (int)sls_c->args[1]); break; case 4: sls_ret = ((int(*)(int, unsigned int, int))sls_c->f_set_level)(sls_cid, sls_wid, ((int(*)(int))sls_c->f_level_for_key)((int)sls_c->args[1])); break; case 5: sls_ret = ((int(*)(int, unsigned int, int))sls_c->f_set_level)(sls_cid, sls_wid, (int)sls_c->args[1]); break; case 6: sls_ret = ((int(*)(int, unsigned int))sls_c->f_get_sublevel)(sls_cid, sls_wid); break; case 7: { int sls_lv = 0; ((int(*)(int, unsigned int, int*))sls_c->f_get_level)(sls_cid, sls_wid, &sls_lv); sls_ret = sls_lv; break; } case 8: { float sls_a = 0; ((int(*)(int, unsigned int, float*))sls_c->f_get_alpha)(sls_cid, sls_wid, &sls_a); sls_ret = sls_dblbits((double)sls_a); break; } case 9: { struct SlsRect { double x, y, w, h; } sls_r = {0,0,0,0}; ((int(*)(int, unsigned int, void*))sls_c->f_get_bounds)(sls_cid, sls_wid, &sls_r); int sls_fld = (int)sls_c->args[1]; double sls_v = sls_fld == 0 ? sls_r.x : (sls_fld == 1 ? sls_r.y : (sls_fld == 2 ? sls_r.w : sls_r.h)); sls_ret = sls_dblbits(sls_v); break; } case 10: { struct SlsPoint { double x, y; } sls_p = { sls_dbl(sls_c->args[1]), sls_dbl(sls_c->args[2]) }; int sls_e = ((int(*)(int, unsigned int, void*))sls_c->f_move_with_group)(sls_cid, sls_wid, &sls_p); void *sls_pool = ((void*(*)(void))sls_c->f_pool_push)(); void *sls_arr = sls_make_array(sls_c, 1, &sls_c->args[0]); ((int(*)(int, void*))sls_c->f_reassoc)(sls_cid, sls_arr); ((void(*)(void*))sls_c->f_pool_pop)(sls_pool); sls_ret = sls_e; break; } case 11: sls_ret = ((int(*)(int, unsigned int, float))sls_c->f_set_alpha)(sls_cid, sls_wid, (float)sls_dbl(sls_c->args[1])); break; case 12: sls_ret = ((int(*)(int, unsigned int, bool))sls_c->f_set_opaque)(sls_cid, sls_wid, sls_c->args[1] != 0); break; case 13: sls_ret = ((int(*)(int, unsigned int, double))sls_c->f_set_resolution)(sls_cid, sls_wid, sls_dbl(sls_c->args[1])); break; case 14: sls_ret = ((int(*)(int, unsigned int, int, int))sls_c->f_set_blur)(sls_cid, sls_wid, (int)sls_c->args[1], (int)sls_c->args[2]); break; case 15: { unsigned long long sls_t[1] = {1ULL << 11}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))sls_c->f_set_tags)(sls_cid, sls_wid, sls_t, 64); break; } case 16: { unsigned long long sls_t[1] = {1ULL << 11}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))sls_c->f_clear_tags)(sls_cid, sls_wid, sls_t, 64); break; } case 17: { unsigned long long sls_t[1] = {1ULL << 3}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))sls_c->f_clear_tags)(sls_cid, sls_wid, sls_t, 64); break; } case 18: { unsigned long long sls_t[1] = {1ULL << 3}; sls_ret = ((int(*)(int, unsigned int, unsigned long long*, int))sls_c->f_set_tags)(sls_cid, sls_wid, sls_t, 64); break; } case 19: sls_ret = ((int(*)(int, unsigned int, int, unsigned int))sls_c->f_order_window)(sls_cid, sls_wid, (int)sls_c->args[1], (unsigned int)sls_c->args[2]); break; case 20: sls_ret = ((int(*)(int, unsigned int, int, unsigned int))sls_c->f_order_window)(sls_cid, sls_wid, 1, 0); break; case 21: { void *sls_tx = ((void*(*)(int))sls_c->f_tx_create)(sls_cid); for (int sls_i = 0; sls_i < sls_c->nargs; ++sls_i) ((int(*)(void*, unsigned int, int, unsigned int))sls_c->f_tx_order_group)(sls_tx, (unsigned int)sls_c->args[sls_i], 1, 0); ((void(*)(void*, int))sls_c->f_tx_commit)(sls_tx, 0); sls_ret = 0; break; } case 22: { unsigned int sls_proxy = (unsigned int)sls_c->args[1]; void *sls_tx = ((void*(*)(int))sls_c->f_tx_create)(sls_cid); ((int(*)(void*, unsigned int, int, unsigned int))sls_c->f_tx_order_group)(sls_tx, sls_proxy, 1, sls_wid); ((int(*)(void*, unsigned int, float))sls_c->f_tx_set_alpha)(sls_tx, sls_wid, 0.0f); ((void(*)(void*, int))sls_c->f_tx_commit)(sls_tx, 0); sls_ret = 0; break; } case 23: { unsigned int sls_proxy = (unsigned int)sls_c->args[1]; void *sls_tx = ((void*(*)(int))sls_c->f_tx_create)(sls_cid); ((int(*)(void*, unsigned int, float))sls_c->f_tx_set_alpha)(sls_tx, sls_wid, 1.0f); ((int(*)(void*, unsigned int, int, unsigned int))sls_c->f_tx_order_group)(sls_tx, sls_proxy, 0, sls_wid); ((void(*)(void*, int))sls_c->f_tx_commit)(sls_tx, 0); sls_ret = 0; break; } case 24: { void *sls_pool = ((void*(*)(void))sls_c->f_pool_push)(); void *sls_arr = sls_make_array(sls_c, 1, &sls_c->args[0]); ((int(*)(int, void*, unsigned long long))sls_c->f_move_windows_space)(sls_cid, sls_arr, (unsigned long long)sls_c->args[1]); ((void(*)(void*))sls_c->f_pool_pop)(sls_pool); sls_ret = 0; break; } case 25: { void *sls_pool = ((void*(*)(void))sls_c->f_pool_push)(); void *sls_arr = sls_make_array(sls_c, sls_c->nargs - 1, &sls_c->args[1]); ((int(*)(int, void*, unsigned long long))sls_c->f_move_windows_space)(sls_cid, sls_arr, (unsigned long long)sls_c->args[0]); ((void(*)(void*))sls_c->f_pool_pop)(sls_pool); sls_ret = 0; break; } default: sls_st = 1; sls_ret = 0; break; } sls_c->ret = sls_ret; sls_c->status = sls_st; ((int(*)(void*))sls_c->f_sem_post)(sls_c->done_sem); } }"#

enum Op: Int32 {
    case ping = 1
    case sublayer = 2
    case sublayerRaw = 3
    case layer = 4
    case layerRaw = 5
    case getSublevel = 6
    case getLevel = 7
    case getAlpha = 8
    case getBounds = 9
    case windowMove = 10
    case windowOpacity = 11
    case windowOpaque = 12
    case windowResolution = 13
    case windowBlur = 14
    case windowStickyOn = 15
    case windowStickyOff = 16
    case windowShadowOn = 17
    case windowShadowOff = 18
    case windowOrder = 19
    case windowRaise = 20
    case windowOrderIn = 21
    case swapProxyIn = 22
    case swapProxyOut = 23
    case windowToSpace = 24
    case windowsToSpace = 25
    case quit = 99
}

let opByName: [String: Op] = [
    "ping": .ping,
    "sublayer": .sublayer,
    "sublayer_raw": .sublayerRaw,
    "layer": .layer,
    "layer_raw": .layerRaw,
    "get_sublevel": .getSublevel,
    "get_level": .getLevel,
    "get_alpha": .getAlpha,
    "get_bounds": .getBounds,
    "window_move": .windowMove,
    "window_opacity": .windowOpacity,
    "window_opaque": .windowOpaque,
    "window_resolution": .windowResolution,
    "window_blur": .windowBlur,
    "window_sticky_on": .windowStickyOn,
    "window_sticky_off": .windowStickyOff,
    "window_shadow_on": .windowShadowOn,
    "window_shadow_off": .windowShadowOff,
    "window_order": .windowOrder,
    "window_raise": .windowRaise,
    "window_order_in": .windowOrderIn,
    "swap_proxy_in": .swapProxyIn,
    "swap_proxy_out": .swapProxyOut,
    "window_to_space": .windowToSpace,
    "windows_to_space": .windowsToSpace,
]

struct GateError: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
    init(_ message: String) { self.message = message }
}

struct ArgSpec {
    let name: String
    let type: String
    let values: [String: Int]?
}

struct Recipe {
    let desc: String
    let args: [ArgSpec]
    let op: Op
}

enum ArgValue {
    case int(Int64)
    case uint(UInt64)
    case float(Double)
    case bool(Bool)
    case list([UInt32])
}

func log(_ msg: String) {
    FileHandle.standardError.write(Data("[sls_gate] \(msg)\n".utf8))
}

func randomHex(_ count: Int) -> String {
    var bytes = [UInt8](repeating: 0, count: count)
    arc4random_buf(&bytes, count)
    return bytes.map { String(format: "%02x", $0) }.joined()
}

func decodeStatus(_ status: Int32) -> Int32 {
    let sig = status & 0x7f
    if sig == 0 { return (status >> 8) & 0xff }
    return -sig
}

func coerceValue(_ spec: ArgSpec, _ values: [String]) throws -> (ArgValue, Int) {
    let t = spec.type
    if t == "list_uint32" || t == "carray_uint32" || t == "objcarray_uint32" {
        if values.isEmpty { throw GateError("empty list for \(spec.name)") }
        var nums: [UInt32] = []
        for v in values {
            guard let n = Int64(v), n >= 1, n <= 0xFFFFFFFF else {
                throw GateError("invalid uint32")
            }
            nums.append(UInt32(n))
        }
        return (.list(nums), values.count)
    }

    guard let v = values.first else { throw GateError("missing argument \(spec.name)") }
    switch t {
    case "int":
        guard let n = Int64(v), n >= -0x80000000, n <= 0x7FFFFFFF else {
            throw GateError("int out of range")
        }
        return (.int(n), 1)
    case "uint32", "uint32_any":
        let lo: Int64 = t == "uint32_any" ? 0 : 1
        guard let n = Int64(v), n >= lo, n <= 0xFFFFFFFF else {
            throw GateError("uint32 out of range")
        }
        return (.uint(UInt64(n)), 1)
    case "uint64":
        guard let n = UInt64(v) else { throw GateError("uint64 out of range") }
        return (.uint(n), 1)
    case "float":
        guard let x = Double(v) else { throw GateError("invalid float") }
        guard x.isFinite else { throw GateError("non-finite float") }
        return (.float(x), 1)
    case "bool":
        switch v {
        case "0", "false": return (.bool(false), 1)
        case "1", "true": return (.bool(true), 1)
        default: throw GateError("invalid bool")
        }
    case "enum":
        guard let mapping = spec.values else { throw GateError("invalid enum value") }
        if let n = mapping[v] { return (.int(Int64(n)), 1) }
        guard let n = Int(v), mapping.values.contains(n) else {
            throw GateError("invalid enum value")
        }
        return (.int(Int64(n)), 1)
    default:
        throw GateError("unsupported arg type \(t)")
    }
}

func asUInt(_ v: ArgValue) -> UInt64 {
    switch v {
    case .int(let n): return UInt64(bitPattern: n)
    case .uint(let u): return u
    case .float(let f): return UInt64(f)
    case .bool(let b): return b ? 1 : 0
    case .list: return 0
    }
}

func asInt(_ v: ArgValue) -> Int64 {
    switch v {
    case .int(let n): return n
    case .uint(let u): return Int64(bitPattern: u)
    case .float(let f): return Int64(f)
    case .bool(let b): return b ? 1 : 0
    case .list: return 0
    }
}

func asBits(_ v: ArgValue) -> UInt64 {
    if case .float(let f) = v { return f.bitPattern }
    return 0
}

func asBool(_ v: ArgValue) -> UInt64 {
    if case .bool(let b) = v { return b ? 1 : 0 }
    return 0
}

func asList(_ v: ArgValue) -> [UInt64] {
    if case .list(let a) = v { return a.map { UInt64($0) } }
    return []
}

func packArgs(_ op: Op, _ vals: [ArgValue]) throws -> (args: [UInt64], nargs: Int) {
    func need(_ n: Int) throws {
        if vals.count != n { throw GateError("bad arguments") }
    }
    switch op {
    case .ping, .quit:
        return ([], 0)
    case .sublayer, .sublayerRaw, .layer, .layerRaw, .getBounds:
        try need(2)
        return ([asUInt(vals[0]), UInt64(bitPattern: asInt(vals[1]))], 2)
    case .getSublevel, .getLevel, .getAlpha, .windowStickyOn, .windowStickyOff,
         .windowShadowOn, .windowShadowOff, .windowRaise:
        try need(1)
        return ([asUInt(vals[0])], 1)
    case .windowMove:
        try need(3)
        return ([asUInt(vals[0]), asBits(vals[1]), asBits(vals[2])], 3)
    case .windowOpacity, .windowResolution:
        try need(2)
        return ([asUInt(vals[0]), asBits(vals[1])], 2)
    case .windowOpaque:
        try need(2)
        return ([asUInt(vals[0]), asBool(vals[1])], 2)
    case .windowBlur:
        try need(3)
        return ([asUInt(vals[0]), UInt64(bitPattern: asInt(vals[1])), UInt64(bitPattern: asInt(vals[2]))], 3)
    case .windowOrder:
        try need(3)
        return ([asUInt(vals[0]), UInt64(bitPattern: asInt(vals[1])), asUInt(vals[2])], 3)
    case .windowOrderIn:
        try need(1)
        let wids = asList(vals[0])
        return (wids, wids.count)
    case .swapProxyIn, .swapProxyOut, .windowToSpace:
        try need(2)
        return ([asUInt(vals[0]), asUInt(vals[1])], 2)
    case .windowsToSpace:
        try need(2)
        let wids = asList(vals[1])
        return ([asUInt(vals[0])] + wids, 1 + wids.count)
    }
}

func extractError(_ out: String) -> String? {
    for line in out.split(separator: "\n", omittingEmptySubsequences: false) {
        let l = String(line)
        if l.contains("error:") && !l.contains("Process is running")
            && !l.contains("Process is not running") {
            return l
        }
    }
    return nil
}

func parseResultValues(_ text: String) -> [Int64] {
    let pattern = "\\([^)]+\\) \\$\\d+ = (-?\\d+|0x[0-9a-fA-F]+)"
    guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
    let ns = text as NSString
    return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
        let s = ns.substring(with: m.range(at: 1))
        if s.hasPrefix("0x") { return Int64(s.dropFirst(2), radix: 16) }
        if let u = UInt64(s) { return Int64(bitPattern: u) }
        return Int64(s)
    }
}

func writeAll(_ fd: Int32, _ bytes: [UInt8]) {
    var off = 0
    while off < bytes.count {
        let n = bytes.withUnsafeBufferPointer { buf in
            write(fd, buf.baseAddress! + off, buf.count - off)
        }
        if n < 0 {
            if errno == EINTR { continue }
            break
        }
        if n == 0 { break }
        off += n
    }
}

func writeFile(_ path: String, _ text: String) {
    let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
    guard fd >= 0 else { return }
    writeAll(fd, Array(text.utf8))
    close(fd)
}

func readFileData(_ path: String) -> Data {
    let fd = open(path, O_RDONLY | O_CLOEXEC)
    guard fd >= 0 else { return Data() }
    defer { close(fd) }
    var out = Data()
    var buf = [UInt8](repeating: 0, count: 65536)
    while true {
        let n = read(fd, &buf, buf.count)
        if n > 0 {
            out.append(contentsOf: buf[0..<n])
        } else if n == 0 {
            break
        } else if errno != EINTR {
            break
        }
    }
    return out
}

func fileSize(_ path: String) -> Int {
    var st = stat()
    guard stat(path, &st) == 0 else { return 0 }
    return Int(st.st_size)
}

func mkdirp(_ path: String, _ mode: mode_t) {
    var st = stat()
    if stat(path, &st) == 0 { return }
    let parent = (path as NSString).deletingLastPathComponent
    if !parent.isEmpty && parent != path { mkdirp(parent, mode) }
    mkdir(path, mode)
}

func runCapture(_ path: String, _ args: [String]) -> (Int32, String)? {
    var fds: [Int32] = [0, 0]
    guard pipe(&fds) == 0 else { return nil }
    _ = fcntl(fds[0], F_SETFD, FD_CLOEXEC)
    _ = fcntl(fds[1], F_SETFD, FD_CLOEXEC)

    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    posix_spawn_file_actions_adddup2(&actions, fds[1], 1)
    posix_spawn_file_actions_addopen(&actions, 2, "/dev/null", O_WRONLY, 0)

    let argv: [UnsafeMutablePointer<CChar>?] = ([path] + args).map { strdup($0) } + [nil]
    var pid: pid_t = 0
    let rc = posix_spawn(&pid, path, &actions, nil, argv, environ)
    posix_spawn_file_actions_destroy(&actions)
    for a in argv { if let p = a { free(p) } }
    close(fds[1])
    if rc != 0 {
        close(fds[0])
        return nil
    }

    var data = Data()
    var buf = [UInt8](repeating: 0, count: 4096)
    while true {
        let n = read(fds[0], &buf, buf.count)
        if n > 0 {
            data.append(contentsOf: buf[0..<n])
        } else if n < 0 && errno == EINTR {
            continue
        } else {
            break
        }
    }
    close(fds[0])
    var status: Int32 = 0
    while waitpid(pid, &status, 0) < 0 && errno == EINTR {}
    return (decodeStatus(status), String(decoding: data, as: UTF8.self))
}

var signalPipeWrite: Int32 = -1

func onSignal(_ sig: Int32) {
    var b = UInt8(truncatingIfNeeded: sig)
    let fd = signalPipeWrite
    if fd >= 0 {
        _ = write(fd, &b, 1)
    }
}

final class Gate {
    let uid: uid_t
    let gid: gid_t
    let pubDir: String
    var privDir: String { "/var/root/.sls/\(uid)" }
    var serviceName: String { "\(bundleID).gate.\(uid)" }

    var inPath: String { privDir + "/in" }
    var outPath: String { privDir + "/out" }
    var lldbPidFile: String { privDir + "/lldb.pid" }
    var readyFile: String { pubDir + "/ready" }
    var pidFile: String { pubDir + "/gate.pid" }
    var mirrorPath: String { pubDir + "/lldb.log" }
    var shmPath: String { pubDir + "/rpc.shm" }
    var reqSemName = ""
    var doneSemName = ""

    let lock = NSLock()
    var lldbPid: pid_t = 0
    var lldbExited = false
    var lldbStatus: Int32 = 0
    var dockPidValue: Int32 = 0
    var exprIndex = 0
    var mirrorOffset = 0
    var cleaning = false

    var shmPtr: UnsafeMutableRawPointer? = nil
    var reqSem: UnsafeMutablePointer<Int32>? = nil
    var doneSem: UnsafeMutablePointer<Int32>? = nil
    var dispatcherReady = false
    var targetArm64e = true

    init() {
        let env = ProcessInfo.processInfo.environment
        var pw: passwd?
        if let name = env["SLS_USER"] {
            pw = getpwnam(name)?.pointee
        }
        if pw == nil {
            var st = stat()
            if stat("/dev/console", &st) == 0, st.st_uid != 0 {
                pw = getpwuid(st.st_uid)?.pointee
            }
        }
        guard let user = pw else {
            log("cannot determine target user (set SLS_USER)")
            exit(1)
        }
        uid = user.pw_uid
        gid = user.pw_gid
        pubDir = String(cString: user.pw_dir) + "/.local/sls"
    }

    func loadCommands() throws -> [String: Recipe] {
        let path = commandsFile
        var st = stat()
        guard stat(path, &st) == 0 else {
            throw GateError("commands registry not found")
        }
        guard st.st_uid == 0 && (st.st_mode & 0o077) == 0 else {
            throw GateError("commands registry must be root:root 0600")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return try parseRegistry(data)
    }

    func dockPid() throws -> Int32 {
        guard let res = runCapture("/usr/bin/pgrep", ["-u", "\(uid)", "-x", "Dock"]), res.0 == 0 else {
            throw GateError("Dock not running")
        }
        for tok in res.1.split(whereSeparator: { $0.isWhitespace }) {
            if let p = Int32(String(tok)) { return p }
        }
        throw GateError("Dock not running")
    }

    func killStaleLldb(_ pid: Int32) {
        let pattern = "lldb --no-lldbinit -o process attach --pid \(pid)"
        for sig in [SIGTERM, SIGKILL] {
            guard let res = runCapture("/usr/bin/pgrep", ["-f", pattern]), res.0 == 0 else {
                return
            }
            let pids = res.1.split(whereSeparator: { $0.isWhitespace })
                .compactMap { Int32(String($0)) }
            if pids.isEmpty { return }
            for p in pids { kill(p, sig) }
            usleep(500_000)
        }
    }

    func lldbHasExited() -> Bool {
        if lldbExited { return true }
        if lldbPid <= 0 { return false }
        var status: Int32 = 0
        let r = waitpid(lldbPid, &status, WNOHANG)
        if r == lldbPid {
            lldbExited = true
            lldbStatus = decodeStatus(status)
            return true
        }
        if r < 0 && errno == ECHILD {
            lldbExited = true
            return true
        }
        return false
    }

    func waitLldbExit(_ timeout: Double) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if lldbHasExited() { return true }
            usleep(20_000)
        }
        return lldbHasExited()
    }

    func writeFifo(_ path: String, _ text: String) {
        let fd = open(path, O_RDWR | O_CLOEXEC)
        guard fd >= 0 else { return }
        writeAll(fd, Array(text.utf8))
        close(fd)
    }

    func mirror(_ data: Data) {
        if data.count <= mirrorOffset { return }
        let chunk = data.subdata(in: mirrorOffset..<data.count)
        mirrorOffset = data.count
        let fd = open(mirrorPath, O_WRONLY | O_APPEND | O_CLOEXEC)
        guard fd >= 0 else { return }
        writeAll(fd, Array(chunk))
        close(fd)
    }

    func tailOfOutput() -> String {
        let data = readFileData(outPath)
        return String(decoding: data.suffix(1200), as: UTF8.self)
    }

    func waitMarker(_ marker: String, timeout: Double) throws -> String {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let data = readFileData(outPath)
            let text = String(decoding: data, as: UTF8.self)
            mirror(data)
            if text.contains(marker) { return text }
            if lldbHasExited() {
                throw GateError("lldb exited with \(lldbStatus):\n\(tailOfOutput())")
            }
            usleep(20_000)
        }
        throw GateError("timeout waiting for \(marker):\n\(tailOfOutput())")
    }

    func sendAndWait(_ lines: [String], marker: String, timeout: Double = 6.0) throws -> String {
        let start = fileSize(outPath)
        writeFifo(inPath, lines.map { $0 + "\n" }.joined())
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let data = readFileData(outPath)
            mirror(data)
            if data.count > start {
                let chunk = String(decoding: data.subdata(in: start..<data.count), as: UTF8.self)
                if chunk.contains(marker) { return chunk }
            }
            if lldbHasExited() {
                throw GateError("lldb exited with \(lldbStatus):\n\(tailOfOutput())")
            }
            usleep(20_000)
        }
        throw GateError("timeout waiting for \(marker):\n\(tailOfOutput())")
    }

    func openLldb(_ pid: Int32) throws -> String {
        mkdirp(privDir, 0o700)
        chmod(privDir, 0o700)
        killStaleLldb(pid)
        unlink(inPath)
        guard mkfifo(inPath, 0o600) == 0 else {
            throw GateError("mkfifo failed: \(String(cString: strerror(errno)))")
        }

        let outFd = open(outPath, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
        guard outFd >= 0 else { throw GateError("cannot open lldb output") }
        fchmod(outFd, 0o600)
        let inFd = open(inPath, O_RDWR | O_CLOEXEC)
        guard inFd >= 0 else {
            close(outFd)
            throw GateError("cannot open lldb input")
        }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        posix_spawn_file_actions_adddup2(&actions, inFd, 0)
        posix_spawn_file_actions_adddup2(&actions, outFd, 1)
        posix_spawn_file_actions_adddup2(&actions, outFd, 2)

        var attr: posix_spawnattr_t?
        posix_spawnattr_init(&attr)
        var defaults = sigset_t()
        sigemptyset(&defaults)
        sigaddset(&defaults, SIGPIPE)
        posix_spawnattr_setsigdefault(&attr, &defaults)
        posix_spawnattr_setflags(&attr, Int16(POSIX_SPAWN_SETSIGDEF))

        let argv: [UnsafeMutablePointer<CChar>?] = [
            strdup("lldb"),
            strdup("--no-lldbinit"),
            strdup("-o"),
            strdup("process attach --pid \(pid)"),
            nil,
        ]
        var newPid: pid_t = 0
        let rc = posix_spawnp(&newPid, "lldb", &actions, &attr, argv, environ)
        posix_spawn_file_actions_destroy(&actions)
        posix_spawnattr_destroy(&attr)
        for a in argv { if let p = a { free(p) } }
        close(inFd)
        close(outFd)
        guard rc == 0 else {
            throw GateError("cannot launch lldb: \(String(cString: strerror(rc)))")
        }

        lldbPid = newPid
        lldbExited = false
        mirrorOffset = 0
        writeFile(lldbPidFile, String(newPid))
        chmod(lldbPidFile, 0o600)

        let nonce = randomHex(8)
        writeFifo(inPath, "process continue\nscript print(\"SLS_BOOT_\(nonce)\")\n")
        let result = try waitMarker("SLS_BOOT_" + nonce, timeout: 20.0)
        if !result.contains("resuming") {
            throw GateError("process continue failed:\n" + String(result.suffix(1200)))
        }
        return result
    }

    func shmWriteU64(_ off: Int, _ v: UInt64) {
        shmPtr?.storeBytes(of: v, toByteOffset: off, as: UInt64.self)
    }

    func shmWriteI64(_ off: Int, _ v: Int64) {
        shmPtr?.storeBytes(of: v, toByteOffset: off, as: Int64.self)
    }

    func shmWriteI32(_ off: Int, _ v: Int32) {
        shmPtr?.storeBytes(of: v, toByteOffset: off, as: Int32.self)
    }

    func shmReadI64(_ off: Int) -> Int64 {
        shmPtr?.load(fromByteOffset: off, as: Int64.self) ?? 0
    }

    func shmReadI32(_ off: Int) -> Int32 {
        shmPtr?.load(fromByteOffset: off, as: Int32.self) ?? 0
    }

    func prepareShm() throws {
        unlink(shmPath)
        let fd = open(shmPath, O_RDWR | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw GateError("cannot create shared memory") }
        guard ftruncate(fd, off_t(shmSize)) == 0 else {
            close(fd)
            throw GateError("cannot size shared memory")
        }
        fchown(fd, uid, gid)
        fchmod(fd, 0o600)
        guard let p = mmap(nil, shmSize, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0), p != MAP_FAILED else {
            close(fd)
            throw GateError("cannot map shared memory")
        }
        close(fd)
        memset(p, 0, shmSize)
        shmPtr = p

        let suffix = randomHex(6)
        reqSemName = "/slskit.\(uid).\(suffix).req"
        doneSemName = "/slskit.\(uid).\(suffix).done"
        sem_unlink(reqSemName)
        sem_unlink(doneSemName)
        let oldMask = umask(0)
        let rs = sem_open(reqSemName, O_CREAT, 0o666, 0)
        let ds = sem_open(doneSemName, O_CREAT, 0o666, 0)
        umask(oldMask)
        guard let rs = rs, Int(bitPattern: rs) != -1 else {
            throw GateError("cannot open request semaphore")
        }
        reqSem = rs
        guard let ds = ds, Int(bitPattern: ds) != -1 else {
            throw GateError("cannot open done semaphore")
        }
        doneSem = ds
    }

    func teardownDispatcher() {
        if dispatcherReady, lldbPid > 0, !lldbHasExited() {
            _ = try? performOp(.quit, args: [], nargs: 0, timeout: 0.5)
        }
        dispatcherReady = false
        if let p = shmPtr {
            munmap(p, shmSize)
            shmPtr = nil
        }
        if let s = reqSem {
            sem_close(s)
            reqSem = nil
        }
        if let s = doneSem {
            sem_close(s)
            doneSem = nil
        }
        sem_unlink(reqSemName)
        sem_unlink(doneSemName)
        unlink(shmPath)
    }

    func abortLldb() {
        if lldbPid > 0 && !lldbHasExited() {
            writeFifo(inPath, "process detach\n")
            usleep(100_000)
            kill(lldbPid, SIGTERM)
            if !waitLldbExit(2.0) {
                kill(lldbPid, SIGKILL)
                _ = waitLldbExit(2.0)
            }
        }
        lldbPid = 0
        lldbExited = false
        dockPidValue = 0
    }

    func setupForDock(_ pid: Int32) throws {
        do {
            try doSetupForDock(pid)
        } catch {
            let marker = "SLS_ABORT_" + randomHex(8)
            _ = try? sendAndWait(["process continue", "script print(\"\(marker)\")"], marker: marker, timeout: 3.0)
            teardownDispatcher()
            abortLldb()
            throw error
        }
    }

    func doSetupForDock(_ pid: Int32) throws {
        try prepareShm()
        let bootOut = try openLldb(pid)
        targetArm64e = bootOut.contains("arm64e")
        exprIndex = 0
        mirrorOffset = 0

        let source = targetArm64e ? dispatcherArm64e : dispatcherArm64
        for sym in forbiddenSymbols where source.contains(sym) {
            throw GateError("forbidden symbol \(sym) in dispatcher")
        }

        var marker = "SLS_DEF_" + randomHex(8)
        var chunk = try sendAndWait(
            ["process interrupt", "expr -p -- " + source, "script print(\"\(marker)\")"],
            marker: marker, timeout: 30.0)
        if let err = extractError(chunk) { throw GateError("dispatcher define failed: \(err)") }

        let pathEsc = shmPath
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        var exprs: [String] = []
        exprs.append("(unsigned long)((void*(*)(void*,unsigned long,int,int,int,long))dlsym((void*)-2,\"mmap\"))(0, \(shmSize), 3, 1, ((int(*)(const char*,int))dlsym((void*)-2,\"open\"))(\"\(pathEsc)\", 2), 0)")
        exprs.append("(unsigned long)((void*(*)(const char*,int))dlsym((void*)-2,\"sem_open\"))(\"\(reqSemName)\", 0)")
        exprs.append("(unsigned long)((void*(*)(const char*,int))dlsym((void*)-2,\"sem_open\"))(\"\(doneSemName)\", 0)")
        for sym in slsSymbols {
            if targetArm64e {
                exprs.append("(unsigned long)__builtin_ptrauth_strip((void*)dlsym((void*)-2,\"\(sym)\"), 0)")
            } else {
                exprs.append("(unsigned long)dlsym((void*)-2,\"\(sym)\")")
            }
        }
        for sym in libcSymbols {
            if targetArm64e {
                exprs.append("(unsigned long)__builtin_ptrauth_strip((void*)dlsym((void*)-2,\"\(sym)\"), 0)")
            } else {
                exprs.append("(unsigned long)dlsym((void*)-2,\"\(sym)\")")
            }
        }
        marker = "SLS_EVAL_" + randomHex(8)
        chunk = try sendAndWait(exprs.map { "expr -- " + $0 } + ["script print(\"\(marker)\")"],
                                marker: marker, timeout: 30.0)
        if let err = extractError(chunk) { throw GateError("setup eval failed: \(err)") }
        let vals = parseResultValues(chunk)
        guard vals.count == exprs.count else {
            throw GateError("setup eval mismatch: got \(vals.count), expected \(exprs.count)")
        }
        let shmAddr = UInt64(vals[0])
        guard vals[1] != -1, vals[2] != -1 else {
            throw GateError("sem_open failed in Dock")
        }
        shmWriteU64(offReqSem, UInt64(vals[1]))
        shmWriteU64(offDoneSem, UInt64(vals[2]))
        let totalFns = slsSymbols.count + libcSymbols.count
        for i in 0..<totalFns {
            shmWriteU64(offFn + i * 8, UInt64(vals[3 + i]))
        }

        let create = "expr -- (int)((int(*)(void*, void*, void*(*)(void*), void*))dlsym((void*)-2,\"pthread_create\"))((void*)\(shmAddr + 2048), 0, sls_dispatcher, (void*)\(shmAddr))"
        marker = "SLS_CREATE_" + randomHex(8)
        chunk = try sendAndWait([create, "script print(\"\(marker)\")"], marker: marker, timeout: 20.0)
        if let err = extractError(chunk) { throw GateError("thread create failed: \(err)") }

        marker = "SLS_GO_" + randomHex(8)
        chunk = try sendAndWait(["process continue", "script print(\"\(marker)\")"], marker: marker, timeout: 10.0)
        if let err = extractError(chunk) { throw GateError("process continue failed: \(err)") }

        dispatcherReady = true
        dockPidValue = pid
        log("dispatcher ready: dock=\(pid) arm64e=\(targetArm64e)")
    }

    func performOp(_ op: Op, args: [UInt64], nargs: Int, timeout: Double = 6.0) throws -> Int64 {
        guard dispatcherReady, let req = reqSem, let done = doneSem else {
            throw GateError("dispatcher not ready")
        }
        shmWriteI32(offStatus, 0)
        shmWriteI32(offOp, op.rawValue)
        shmWriteI32(offNargs, Int32(nargs))
        shmWriteI64(offRet, 0)
        for (i, a) in args.enumerated() where i < 32 {
            shmWriteU64(offArgs + i * 8, a)
        }
        if sem_post(req) != 0 { throw GateError("sem_post failed") }
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            if sem_trywait(done) == 0 { break }
            if Date() >= deadline { throw GateError("dispatcher timeout") }
            usleep(500)
        }
        if shmReadI32(offStatus) != 0 { throw GateError("dispatcher rejected op") }
        return shmReadI64(offRet)
    }

    func ensureReady() throws {
        let cur = try dockPid()
        if dispatcherReady && lldbPid > 0 && !lldbHasExited() && cur == dockPidValue {
            return
        }
        teardownDispatcher()
        abortLldb()
        try setupForDock(cur)
    }

    func handleRequest(_ cmd: String, _ args: [String], configs: [String: Recipe]) -> (Bool, String) {
        do {
            if cmd == "handshake" {
                return (true, "sls/\(version) commands=" + configs.keys.sorted().joined(separator: ","))
            }
            if cmd == "list" {
                var lines: [String] = []
                for name in configs.keys.sorted() {
                    let r = configs[name]!
                    let argNames = r.args.map { "<\($0.name)>" }.joined(separator: " ")
                    let c1 = name.padding(toLength: 22, withPad: " ", startingAt: 0)
                    let c2 = argNames.padding(toLength: 47, withPad: " ", startingAt: 0)
                    lines.append("  " + c1 + c2 + r.desc)
                }
                return (true, lines.joined(separator: "\n"))
            }
            guard let recipe = configs[cmd] else {
                return (false, "unknown command")
            }

            var vals: [ArgValue] = []
            var consumed = 0
            for spec in recipe.args {
                let isMulti = spec.type.hasPrefix("list_") || spec.type.hasSuffix("array_uint32")
                let slice: [String] = isMulti
                    ? Array(args[consumed...])
                    : (consumed < args.count ? [args[consumed]] : [])
                let (value, used) = try coerceValue(spec, slice)
                consumed += isMulti ? slice.count : used
                vals.append(value)
            }
            if consumed != args.count {
                return (false, "too many arguments")
            }
            let packed = try packArgs(recipe.op, vals)

            var result: Int64 = 0
            do {
                lock.lock()
                defer { lock.unlock() }
                try ensureReady()
                result = try performOp(recipe.op, args: packed.args, nargs: packed.nargs)
            } catch {
                return (false, "\(error)")
            }

            let val: String
            switch recipe.op {
            case .getAlpha, .getBounds:
                val = "\(Double(bitPattern: UInt64(bitPattern: result)))"
            default:
                val = String(result)
            }
            return (true, val)
        } catch {
            return (false, "\(error)")
        }
    }

    func serveXPC(_ configs: [String: Recipe]) -> Never {
        let q = DispatchQueue(label: "sls.gate.listener")
        let listener = xpc_connection_create_mach_service(
            serviceName, q, UInt64(XPC_CONNECTION_MACH_SERVICE_LISTENER))
        xpc_connection_set_event_handler(listener) { [weak self] peer in
            guard let self = self, xpc_get_type(peer) == XPC_TYPE_CONNECTION else { return }
            guard xpc_connection_get_euid(peer) == self.uid else {
                xpc_connection_cancel(peer)
                return
            }
            xpc_connection_set_target_queue(peer, DispatchQueue.global())
            xpc_connection_set_event_handler(peer) { [weak self] msg in
                guard let self = self, xpc_get_type(msg) == XPC_TYPE_DICTIONARY else { return }
                let cmd = xpc_dictionary_get_string(msg, "cmd").map { String(cString: $0) } ?? ""
                var args: [String] = []
                if let arr = xpc_dictionary_get_array(msg, "args") {
                    for i in 0..<xpc_array_get_count(arr) {
                        if let s = xpc_array_get_string(arr, i) { args.append(String(cString: s)) }
                    }
                }
                let (ok, value) = self.handleRequest(cmd, args, configs: configs)
                let reply = xpc_dictionary_create_reply(msg) ?? xpc_dictionary_create(nil, nil, 0)
                xpc_dictionary_set_bool(reply, "ok", ok)
                xpc_dictionary_set_string(reply, ok ? "value" : "error", value)
                if let remote = xpc_dictionary_get_remote_connection(msg) {
                    xpc_connection_send_message(remote, reply)
                }
            }
            xpc_connection_resume(peer)
        }
        xpc_connection_resume(listener)
        writeFile(readyFile, "ok\n")
        chown(readyFile, uid, gid)
        chmod(readyFile, 0o600)
        log("ready: gate=\(getpid()) commands=\(configs.count)")
        dispatchMain()
    }

    func cleanup(signal sig: Int32?) {
        if cleaning { return }
        cleaning = true
        signal(SIGTERM, SIG_IGN)
        signal(SIGINT, SIG_IGN)
        log("cleanup signal=\(sig.map(String.init) ?? "None")")

        teardownDispatcher()
        if lldbPid > 0 && !lldbHasExited() {
            writeFifo(inPath, "process detach\n")
            usleep(100_000)
            kill(lldbPid, SIGTERM)
            if !waitLldbExit(2.0) {
                kill(lldbPid, SIGKILL)
                _ = waitLldbExit(2.0)
            }
        }

        let mine: Bool
        if let s = try? String(contentsOfFile: pidFile, encoding: .utf8) {
            mine = s.trimmingCharacters(in: .whitespacesAndNewlines) == String(getpid())
        } else {
            mine = false
        }
        if mine {
            for p in [readyFile, pidFile, lldbPidFile] { unlink(p) }
        }
        exit(0)
    }

    func setupSignals() {
        var fds: [Int32] = [0, 0]
        guard pipe(&fds) == 0 else {
            log("pipe failed")
            exit(1)
        }
        _ = fcntl(fds[0], F_SETFD, FD_CLOEXEC)
        _ = fcntl(fds[1], F_SETFD, FD_CLOEXEC)
        signalPipeWrite = fds[1]
        signal(SIGTERM, onSignal)
        signal(SIGINT, onSignal)
        let readFd = fds[0]
        Thread.detachNewThread { [weak self] in
            guard let self = self else { return }
            while true {
                var b: UInt8 = 0
                let n = read(readFd, &b, 1)
                if n == 1 {
                    self.cleanup(signal: Int32(b))
                } else if n < 0 && errno == EINTR {
                    continue
                } else {
                    break
                }
            }
        }
    }

    func run() {
        umask(0o077)
        signal(SIGPIPE, SIG_IGN)
        mkdirp(privDir, 0o700)
        chmod(privDir, 0o700)
        signal(SIGHUP, SIG_IGN)
        setupSignals()

        let parent = (pubDir as NSString).deletingLastPathComponent
        mkdirp(parent, 0o700)
        chown(parent, uid, gid)
        chmod(parent, 0o700)
        mkdirp(pubDir, 0o700)
        chown(pubDir, uid, gid)
        chmod(pubDir, 0o700)
        writeFile(mirrorPath, "")
        chown(mirrorPath, uid, gid)
        chmod(mirrorPath, 0o600)

        let configs: [String: Recipe]
        do {
            configs = try loadCommands()
        } catch {
            log("startup failed: \(error)")
            exit(1)
        }

        writeFile(pidFile, String(getpid()))
        chown(pidFile, uid, gid)
        chmod(pidFile, 0o600)

        serveXPC(configs)
    }
}

func parseRegistry(_ data: Data) throws -> [String: Recipe] {
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw GateError("commands registry must be a JSON object")
    }
    var out: [String: Recipe] = [:]
    for (name, raw) in root {
        guard let dict = raw as? [String: Any] else {
            throw GateError("invalid recipe \(name)")
        }
        guard let opName = dict["op"] as? String, let op = opByName[opName] else {
            throw GateError("invalid op in \(name)")
        }
        var args: [ArgSpec] = []
        if let rawArgs = dict["args"] {
            guard let arr = rawArgs as? [[String: Any]] else {
                throw GateError("invalid args in \(name)")
            }
            for a in arr {
                guard let n = a["name"] as? String, let t = a["type"] as? String else {
                    throw GateError("invalid arg in \(name)")
                }
                let values = (a["values"] as? [String: Any])?
                    .compactMapValues { ($0 as? NSNumber)?.intValue }
                args.append(ArgSpec(name: n, type: t, values: values))
            }
        }
        out[name] = Recipe(desc: dict["desc"] as? String ?? "", args: args, op: op)
    }
    return out
}

func runSelfTest(registry: String?) -> Bool {
    var failures = 0
    func check(_ cond: Bool, _ name: String) {
        if !cond {
            failures += 1
            log("selftest failed: \(name)")
        }
    }
    func expectThrow(_ name: String, _ body: () throws -> Void) {
        do {
            try body()
            check(false, name)
        } catch {}
    }
    func spec(_ name: String, _ type: String, _ values: [String: Int]? = nil) -> ArgSpec {
        ArgSpec(name: name, type: type, values: values)
    }
    func coerceOK(_ s: ArgSpec, _ v: [String]) -> (ArgValue, Int)? {
        try? coerceValue(s, v)
    }
    func isInt(_ v: ArgValue?, _ n: Int64) -> Bool {
        if case .int(let x)? = v { return x == n }
        return false
    }
    func isUInt(_ v: ArgValue?, _ n: UInt64) -> Bool {
        if case .uint(let x)? = v { return x == n }
        return false
    }

    check(isInt(coerceOK(spec("x", "int"), ["42"])?.0, 42), "int")
    check(isInt(coerceOK(spec("x", "int"), ["-5"])?.0, -5), "int negative")
    expectThrow("int overflow") { _ = try coerceValue(spec("x", "int"), ["2147483648"]) }
    expectThrow("int junk") { _ = try coerceValue(spec("x", "int"), ["abc"]) }
    expectThrow("missing arg") { _ = try coerceValue(spec("x", "int"), []) }

    check(isUInt(coerceOK(spec("x", "uint32"), ["4294967295"])?.0, 4294967295), "uint32 max")
    expectThrow("uint32 zero") { _ = try coerceValue(spec("x", "uint32"), ["0"]) }
    expectThrow("uint32 overflow") { _ = try coerceValue(spec("x", "uint32"), ["4294967296"]) }
    check(isUInt(coerceOK(spec("x", "uint32_any"), ["0"])?.0, 0), "uint32_any zero")

    check(isUInt(coerceOK(spec("x", "uint64"), ["18446744073709551615"])?.0, 18446744073709551615), "uint64 max")
    expectThrow("uint64 negative") { _ = try coerceValue(spec("x", "uint64"), ["-1"]) }
    expectThrow("uint64 overflow") { _ = try coerceValue(spec("x", "uint64"), ["18446744073709551616"]) }

    if case .float(let f)? = coerceOK(spec("x", "float"), ["0.5"])?.0 {
        check(f == 0.5, "float")
    } else { check(false, "float") }
    check(coerceOK(spec("x", "float"), ["1e-3"]) != nil, "float exponent")
    expectThrow("float nan") { _ = try coerceValue(spec("x", "float"), ["nan"]) }
    expectThrow("float inf") { _ = try coerceValue(spec("x", "float"), ["inf"]) }
    expectThrow("float junk") { _ = try coerceValue(spec("x", "float"), ["abc"]) }

    if case .bool(let b)? = coerceOK(spec("x", "bool"), ["true"])?.0 { check(b, "bool true") } else { check(false, "bool true") }
    if case .bool(let b)? = coerceOK(spec("x", "bool"), ["0"])?.0 { check(!b, "bool 0") } else { check(false, "bool 0") }
    expectThrow("bool junk") { _ = try coerceValue(spec("x", "bool"), ["yes"]) }

    let lv = spec("level", "enum", ["auto": 0, "above": 5, "normal": 4])
    check(isInt(coerceOK(lv, ["above"])?.0, 5), "enum name")
    check(isInt(coerceOK(lv, ["5"])?.0, 5), "enum number")
    expectThrow("enum unknown") { _ = try coerceValue(lv, ["6"]) }
    expectThrow("enum junk") { _ = try coerceValue(lv, ["foo"]) }

    let list = spec("wids", "list_uint32")
    if case .list(let a)? = coerceOK(list, ["1", "2", "3"])?.0 {
        check(a == [1, 2, 3], "list_uint32")
    } else { check(false, "list_uint32") }
    check(coerceOK(list, ["1", "2", "3"])?.1 == 3, "list_uint32 count")
    expectThrow("list empty") { _ = try coerceValue(list, []) }
    expectThrow("list zero") { _ = try coerceValue(list, ["0"]) }
    expectThrow("list junk") { _ = try coerceValue(list, ["x"]) }

    let packedSub = try? packArgs(.sublayer, [.uint(123), .int(5)])
    check(packedSub?.args == [123, 5] && packedSub?.nargs == 2, "pack sublayer")
    let packedMove = try? packArgs(.windowMove, [.uint(9), .float(1.5), .float(-2.25)])
    check(packedMove?.args.count == 3 && packedMove?.args[0] == 9
          && packedMove?.args[1] == Double(1.5).bitPattern
          && packedMove?.args[2] == Double(-2.25).bitPattern, "pack window_move")
    let packedOrderIn = try? packArgs(.windowOrderIn, [.list([11, 22, 33])])
    check(packedOrderIn?.args == [11, 22, 33] && packedOrderIn?.nargs == 3, "pack window_order_in")
    let packedSpace = try? packArgs(.windowsToSpace, [.uint(99), .list([11, 22])])
    check(packedSpace?.args == [99, 11, 22] && packedSpace?.nargs == 3, "pack windows_to_space")

    let results = parseResultValues("(unsigned long) $0 = 12345\n(int) $1 = -7\n(unsigned long) $2 = 18446744073709551615\n")
    check(results == [12345, -7, -1], "parseResultValues")
    check(parseResultValues("no results") == [], "parseResultValues empty")

    check(extractError("ok\nerror: boom\nProcess is running\n") == "error: boom", "extractError")
    check(extractError("error: Process is running\n") == nil, "extractError running")
    check(extractError("all good") == nil, "extractError none")

    if let pw = getpwuid(getuid()) {
        setenv("SLS_USER", pw.pointee.pw_name, 1)
        let g = Gate()
        let cfgs = [
            "ping": Recipe(desc: "p", args: [], op: .ping),
            "sublayer": Recipe(desc: "s", args: [
                ArgSpec(name: "wid", type: "uint32", values: nil),
                ArgSpec(name: "level", type: "enum", values: ["above": 5]),
            ], op: .sublayer),
        ]
        let hs = g.handleRequest("handshake", [], configs: cfgs)
        check(hs.0 && hs.1 == "sls/0.1.0 commands=ping,sublayer", "handleRequest handshake")
        let unk = g.handleRequest("nope", [], configs: cfgs)
        check(!unk.0 && unk.1 == "unknown command", "handleRequest unknown")
        let bad = g.handleRequest("sublayer", ["1", "nope"], configs: cfgs)
        check(!bad.0 && bad.1 == "invalid enum value", "handleRequest bad enum")
        let miss = g.handleRequest("sublayer", [], configs: cfgs)
        check(!miss.0 && miss.1 == "missing argument wid", "handleRequest missing arg")
        let extra = g.handleRequest("ping", ["1"], configs: cfgs)
        check(!extra.0 && extra.1 == "too many arguments", "handleRequest extra args")
        let list = g.handleRequest("list", [], configs: cfgs)
        check(list.0 && list.1.contains("ping") && list.1.contains("<wid> <level>"), "handleRequest list")
    }

    if let path = registry {
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            let cfgs = try parseRegistry(data)
            check(!cfgs.isEmpty, "registry empty")
            check(cfgs["ping"]?.op == .ping, "registry has ping")
            check(cfgs["window_opacity_fade"] == nil, "registry has no client-only command")
        } catch {
            check(false, "registry: \(error)")
        }
    }

    if failures == 0 {
        print("selftest ok")
        return true
    }
    log("selftest failures: \(failures)")
    return false
}

if let i = CommandLine.arguments.firstIndex(of: "--selftest") {
    let reg = i + 1 < CommandLine.arguments.count ? CommandLine.arguments[i + 1] : nil
    exit(runSelfTest(registry: reg) ? 0 : 1)
}

let gate = Gate()
gate.run()
