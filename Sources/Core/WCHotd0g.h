// SPDX-License-Identifier: GPL-3.0-only
//
//  WCHotd0g.h
//  hotd0g 通道：让 siriactionsd 解析我们伪造的 FileProvider 书签，拿它发出来的
//  sandbox extension。不需要 App Group，能到 /private/var/mobile/Containers
// 和 /private/var/mobile/Media —— 微信容器就在前者里。
//
//  实现移植自 HDManager 0.7.3（hseons/HDManager，GPL-3.0）的
//  Hotd0gShim（上游 hotd0g / WQ Files）：carrier 多来源搜索与持久化、
//  连接探活与身份检查、Photos/Library/fid/plain 三路由。能到
//  /private/var/mobile/{Containers,Media,Library}。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 这条通道能不能到 path（只看静态可达性，不发消息）。
BOOL WCHotd0gCanReach(NSString *path);

/// 为 path 申请扩展。成功返回 handle（用 WCHotd0gRelease 释放），失败返回负数。
/// method 输出走的是哪条子路由 / 为什么失败，用于诊断。
int64_t WCHotd0gGrant(NSString *path, NSString *_Nullable *_Nullable method);

/// LocalStorage 的 `fid=<inode>` 子路由，用于 Photos 穿越够不到的路径。
int64_t WCHotd0gGrantFID(int64_t inode, NSString *_Nullable *_Nullable method);

/// 释放 WCHotd0gGrant 返回的 handle。
void WCHotd0gRelease(int64_t handle);

/// 重置连接与载体缓存（切换路由、重新授权时用）。
void WCHotd0gReset(void);

/// 一次性诊断文本：连接、引导、载体 blob、最近一次授权的解析结果。
NSString *WCHotd0gDiagnostics(void);

NS_ASSUME_NONNULL_END
