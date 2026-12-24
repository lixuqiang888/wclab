// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
//
//  WCSandbox.h
//  沙盒扩展获取 + 微信数据容器定位。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 逃逸通道。hotd0g 不需要 App Group，能到 /private/var/mobile/{Containers,Media}；
/// worse_query 走 App Group + 容器查询。默认 hotd0g。
typedef NS_ENUM(NSInteger, WCEscaperMethod) {
    WCEscaperMethodHotd0g = 0,
    WCEscaperMethodWorseQuery = 1,
};

/// 当前选中的通道（未设置过时是 hotd0g）。
WCEscaperMethod WCEscaperMethodSelected(void);
/// 切换通道；会清掉上一条通道的连接与缓存。
void WCSetEscaperMethod(WCEscaperMethod method);
/// "hotd0g" / "worse_query"。
NSString *WCEscaperMethodName(WCEscaperMethod method);

/// 本 App 生效签名里带的所有 App Group。
NSArray<NSString *> *WCEntitledAppGroups(void);

/// 候选 Group（手动指定 → 本次成功过的 → 签名里真实有的），已去重；签名没有 Group 时为空。
NSArray<NSString *> *WCAppGroupCandidates(void);

/// 候选里真正存在容器的那些（可以拿来做 worse_query）。
NSArray<NSString *> *WCUsableAppGroups(void);

/// 选出一个可用的 App Group（优先本次已成功过的）。
NSString *_Nullable WCResolvedAppGroup(void);

/// 手动指定 Group（nil / 空串表示清除）。用于签名工具改写 Group 的情况。
void WCSetAppGroupOverride(NSString *_Nullable group);
NSString *_Nullable WCAppGroupOverride(void);

/// 为 path 申请沙盒扩展：逐个 Group、std/alt 两种 flag 试，成功返回 handle（>=0）。
/// method 输出每次尝试的结果，用于诊断。
int64_t WCGrantAccess(NSString *path, NSString *_Nullable *_Nullable method);

/// 释放 WCGrantAccess 拿到的 handle。
void WCReleaseAccess(int64_t handle);

/// 进程是否在运行（用于提醒：微信没退出就写缓存会被它自己的实验表覆盖）。
BOOL WCProcessIsRunning(NSString *name);

/// 给 mmexpt 下的两个缓存文件加/去 UF_IMMUTABLE，防止微信启动后把实验表写回覆盖。
BOOL WCSetCacheFilesLocked(NSString *dir, BOOL locked);

/// 两个缓存文件当前是否带 UF_IMMUTABLE。
BOOL WCCacheFilesLocked(NSString *dir);

/// 完整诊断文本：签名 Group、候选容器、逐组授权结果、微信容器与 Group 缓存状态。
/// 生成过程中会真的去申请一次扩展，耗时约 1 秒。
NSString *WCAppGroupDiagnostics(void);

/// 一个已安装的微信（含多开分身）。
@interface WCWeChatApp : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *containerPath;
@end

/// 列出所有微信（含多开）：LaunchServices 列举 → SpringBoardServices → LaunchServices 数据库，逐级兜底；按安装包认，不看 Bundle ID。
NSArray<WCWeChatApp *> *WCWeChatApps(void);

/// 当前选中的微信容器（多开时用于固定操作对象）。
void WCSetPreferredContainer(NSString *_Nullable path);
NSString *_Nullable WCPreferredContainer(void);

/// 在指定容器里找 mmexpt 目录（多开时直接指定分身容器）。
NSArray<NSString *> *WCExptDirectoriesInContainer(NSString *container, NSString *_Nullable *_Nullable diagnostic);

/// 消费一条外部沙盒扩展 Token（如来自 Facet / blobswap 激活助手），成功返回 handle（>=0）。
int64_t WCConsumeSandboxToken(NSString *token);

/// 启动时自动恢复并消费之前保存的外部沙盒 Token，返回已生效的路径列表。
NSArray<NSString *> *WCConsumeSavedSandboxTokens(void);

/// 解析并消费剪贴板中的一条或多条换行分隔 Token，持久化有效 Token，返回成功消费条数。
NSInteger WCImportSandboxTokens(NSString *raw, NSArray<NSString *> *_Nullable *_Nullable addedPaths);

/// 当前进程已生效的外部沙盒 Token 路径列表。
NSArray<NSString *> *WCActiveSandboxTokenPaths(void);

/// 清除已保存的外部沙盒 Token（同时释放本进程已消费的扩展 handle）。
void WCClearSandboxTokens(void);

/// 激活助手发行 Token 的三条根路径（与 HDManager / blobswap 一致）。
NSArray<NSString *> *WCActivationTokenRoots(void);

/// 作为激活助手发行三条根路径的读写 Token：先经当前逃逸通道拿到路径权限，
/// 再用 sandbox_extension_issue_file 发行。返回字典：
/// tokens（NSArray<NSString *>）、text（换行拼接，可直接复制）、
/// failed（NSArray<NSString *>，每条失败的路径与原因，不含 Token 内容）。
/// 移植自 HDManager 的 WQMSandboxTokenStore.issueActivationTokens（GPL-3.0）。
NSDictionary<NSString *, id> *WCIssueActivationTokens(void);

/// 已生效 Token 是否覆盖 path（等于根路径或在其之下）。
BOOL WCHasSandboxTokenCoverage(NSString *path);

/// 安装后首次启动自动生成并直接导入 Token：三条根路径已被已保存 Token
/// 覆盖时直接返回 0 不做任何事；否则发行后立即导入本 App 并持久化，
/// 返回成功导入条数。失败（连不上 hotd0g 等）返回 0，用户可到
/// 设置 → 沙盒 Token 手动生成/导入。应在后台线程调用。
NSInteger WCAutoIssueAndImportSandboxTokens(void);

NS_ASSUME_NONNULL_END
