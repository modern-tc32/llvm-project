; RUN: llc -mtriple=tc32-unknown-none-elf -O2 -verify-machineinstrs -o - %s | FileCheck %s
; REQUIRES: asserts

; Regression for ARMConstantIslands on TC32. When the last entry of an island
; becomes dead, the island block is emptied and its alignment is lowered from 4
; to 1. The offset of a block includes the padding for its own alignment, so
; the offset and known bits of the emptied block must be recomputed as well.
; Otherwise verifyIncrementalFunctionState() fails with "stale BBInfo offset".
; Reduced from the Zigbee NWK receive handler (tl_zbMacMcpsDataIndicationHandler).

; CHECK-LABEL: tl_zbMacMcpsDataIndicationHandler:
; CHECK: .Lfunc_end0:

target datalayout = "e-m:e-p:32:32-Fi8-i64:64-v128:64:128-a:0:32-n32-S64"
target triple = "tc32-unknown-none-elf"

%struct.nwk_ctx_t = type <{ %struct.anon, %union.anon, ptr, i32, i8, i16, i8, i8, i16, [8 x i16], %struct.manyToOne_repair_t, %struct.srcRoute_repair_t }>
%struct.anon = type { [16 x i8], [16 x i8] }
%union.anon = type { ptr }
%struct.manyToOne_repair_t = type { i16, i16, i16, i16 }
%struct.srcRoute_repair_t = type { i16, i16 }
%struct.nwk_rx_t = type <{ ptr, ptr, ptr, i32, i16, i16, i16, i8, i8, i8, i8, i8, %struct.nwk_hdr_t, i8 }>
%struct.nwk_hdr_t = type { i16, i16, %struct.nwkFrameCtrl_t, i8, i8, [8 x i8], [8 x i8], %struct.nwkMcastCtrl_t, i8, %struct.srcRouteSubframe_t }
%struct.nwkFrameCtrl_t = type { i16 }
%struct.nwkMcastCtrl_t = type { i8 }
%struct.srcRouteSubframe_t = type <{ i8, i8, ptr }>

@g_zbNwkCtx = external global %struct.nwk_ctx_t

; Function Attrs: optsize
define i8 @tl_zbMacMcpsDataIndicationHandler(ptr %arg, ptr %0, ptr %1, i8 %2, ptr %macSrc, i16 %3, i8 %4, i8 %5, i1 %or.cond546.not, i32 %conv213, i16 %6, i16 %7, i16 %8) #0 {
entry:
  %rx = alloca %struct.nwk_rx_t, align 4
  %call5 = call i16 null(ptr null)
  %cmp12 = icmp eq i16 %7, -1
  br i1 %cmp12, label %if.then14, label %if.end29

if.then14:                                        ; preds = %entry
  %bf.load592 = load i8, ptr @g_zbNwkCtx, align 1
  ret i8 %bf.load592

if.end29:                                         ; preds = %entry
  %bf.load = load i8, ptr @g_zbNwkCtx, align 1
  %bf.clear = and i8 %bf.load, 15
  %cmp31 = icmp eq i8 %bf.clear, 1
  br i1 %cmp31, label %if.then33, label %if.end34

if.then33:                                        ; preds = %if.end29
  %call.i551 = call i8 @zb_buf_free(ptr %arg)
  ret i8 0

if.end34:                                         ; preds = %if.end29
  br i1 true, label %if.then38, label %if.end50

if.then38:                                        ; preds = %if.end34
  %cmp41 = icmp ult i8 %4, 3
  %or.cond449 = select i1 %cmp41, i1 false, i1 %or.cond546.not
  br i1 %or.cond449, label %if.then47, label %if.end48

if.then47:                                        ; preds = %if.then38
  ret i8 0

if.end48:                                         ; preds = %if.then38
  %call49 = call i8 null(ptr null, ptr null)
  ret i8 0

if.end50:                                         ; preds = %if.end34
  %bf.load60 = load i16, ptr getelementptr inbounds nuw (i8, ptr @g_zbNwkCtx, i32 45), align 1
  %tobool = icmp ne i16 %bf.load60, 0
  %or.cond450 = or i1 false, %tobool
  br i1 %or.cond450, label %if.end64, label %if.then63

if.then63:                                        ; preds = %if.end50
  ret i8 0

if.end64:                                         ; preds = %if.end50
  %cmp66 = icmp ne i8 %4, 0
  %conv10 = and i8 %5, 3
  %cmp70 = icmp ugt i8 %conv10, 1
  %or.cond451 = select i1 %cmp66, i1 false, i1 %cmp70
  br i1 %or.cond451, label %if.then72, label %if.end73

if.then72:                                        ; preds = %if.end64
  ret i8 0

if.end73:                                         ; preds = %if.end64
  %cmp75.not = icmp eq i8 0, 1
  %or.cond545 = select i1 %cmp75.not, i1 false, i1 false
  br i1 %or.cond545, label %if.end83, label %if.then82

if.then82:                                        ; preds = %if.end73
  call void null(ptr null)
  ret i8 0

if.end83:                                         ; preds = %if.end73
  %call84 = call ptr null(ptr null, i32 0, i32 0)
  %9 = load i16, ptr null, align 1
  %cmp93 = icmp ne i16 %9, -1
  %storedv95 = zext i1 %cmp93 to i8
  store i8 %storedv95, ptr %macSrc, align 2
  store i8 %5, ptr %arg, align 1
  store i8 1, ptr null, align 4
  %call1001 = call fastcc i16 null(ptr null, i16 0)
  %cmp102 = icmp eq i16 1, 0
  br i1 %cmp102, label %if.then104, label %if.end105

if.then104:                                       ; preds = %if.end83
  call void null(ptr null)
  %call.i556 = call i8 @zb_buf_free(ptr null)
  ret i8 0

if.end105:                                        ; preds = %if.end83
  br i1 %or.cond546.not, label %if.end112, label %if.then111

if.then111:                                       ; preds = %if.end105
  %call.i557 = call i8 @zb_buf_free(ptr null)
  ret i8 0

if.end112:                                        ; preds = %if.end105
  %call114 = call i8 null(ptr null, ptr %1)
  %cmp117.not = icmp eq i16 %6, 1
  br i1 %cmp117.not, label %if.end120, label %if.then119

if.then119:                                       ; preds = %if.end112
  ret i8 0

if.end120:                                        ; preds = %if.end112
  %cmp123 = icmp eq i8 0, 0
  br i1 %cmp123, label %if.then125, label %if.end126

if.then125:                                       ; preds = %if.end120
  call void null(ptr null)
  ret i8 0

if.end126:                                        ; preds = %if.end120
  %hdr113 = getelementptr i8, ptr %rx, i32 27
  %10 = load i16, ptr %hdr113, align 1
  %11 = load i16, ptr null, align 1
  br i1 true, label %if.end138, label %if.then137

if.then137:                                       ; preds = %if.end126
  ret i8 0

if.end138:                                        ; preds = %if.end126
  %tobool142 = icmp ne i8 %2, 0
  %or.cond452 = select i1 %or.cond546.not, i1 true, i1 %tobool142
  br i1 %or.cond452, label %if.end144, label %if.then143

if.then143:                                       ; preds = %if.end138
  ret i8 0

if.end144:                                        ; preds = %if.end138
  %12 = load i16, ptr %0, align 4
  %call.i562 = call i16 null()
  %cmp149.not = icmp eq i16 %12, 0
  br i1 %cmp149.not, label %if.end152, label %if.then151

if.then151:                                       ; preds = %if.end144
  ret i8 0

if.end152:                                        ; preds = %if.end144
  br i1 true, label %land.lhs.true161, label %if.end169

land.lhs.true161:                                 ; preds = %if.end152
  ret i8 0

if.end169:                                        ; preds = %if.end152
  %cmp171 = icmp ult i16 0, -8
  br i1 %cmp171, label %if.then173, label %if.end186

if.then173:                                       ; preds = %if.end169
  %cmp176 = icmp eq i16 %11, 0
  br i1 %cmp176, label %if.then178, label %if.end179

if.then178:                                       ; preds = %if.then173
  ret i8 0

if.end179:                                        ; preds = %if.then173
  br i1 true, label %if.end186, label %if.then184

if.then184:                                       ; preds = %if.end179
  ret i8 0

if.end186:                                        ; preds = %if.end179, %if.end169
  %bf.load189 = load i16, ptr null, align 1
  %13 = and i16 %bf.load189, 1
  %tobool193.not = icmp eq i16 %13, 0
  br i1 %tobool193.not, label %if.end230, label %if.then194

if.then194:                                       ; preds = %if.end186
  br i1 %or.cond546.not, label %if.then206, label %if.end207

if.then206:                                       ; preds = %if.then194
  call void null(ptr %arg)
  %call.i573 = load i8, ptr null, align 1
  ret i8 %call.i573

if.end207:                                        ; preds = %if.then194
  %14 = load ptr, ptr null, align 1
  %mul = shl i32 %conv213, 1
  %add.ptr = getelementptr i8, ptr %14, i32 %mul
  %call214 = call i16 null(ptr %add.ptr)
  %cmp217 = icmp eq i16 %3, %6
  %or.cond454 = select i1 %or.cond546.not, i1 true, i1 %cmp217
  br i1 %or.cond454, label %land.end.if.end230_crit_edge, label %if.then226

land.end.if.end230_crit_edge:                     ; preds = %if.end207
  %bf.load233.pre = load i16, ptr null, align 1
  br label %if.end230

if.then226:                                       ; preds = %if.end207
  ret i8 0

if.end230:                                        ; preds = %land.end.if.end230_crit_edge, %if.end186
  %bf.load233 = phi i16 [ %bf.load233.pre, %land.end.if.end230_crit_edge ], [ %bf.load189, %if.end186 ]
  %15 = and i16 %bf.load233, 1
  %tobool237.not = icmp eq i16 %15, 0
  br i1 %tobool237.not, label %if.else, label %if.then238

if.then238:                                       ; preds = %if.end230
  store i8 0, ptr null, align 1
  %call243 = call i1 null(ptr null, i8 0, ptr null)
  %cmp248 = icmp ugt i16 %8, %3
  br i1 %cmp248, label %if.then250, label %if.end251

if.then250:                                       ; preds = %if.then238
  ret i8 0

if.end251:                                        ; preds = %if.then238
  br i1 true, label %if.then271, label %if.end279

if.else:                                          ; preds = %if.end230
  ret i8 0

if.then271:                                       ; preds = %if.end251
  br i1 true, label %if.then276, label %if.end279

if.then276:                                       ; preds = %if.then271
  ret i8 0

if.end279:                                        ; preds = %if.then271, %if.end251
  br i1 %or.cond546.not, label %if.end331, label %if.then282

if.then282:                                       ; preds = %if.end279
  %bf.load283 = load i16, ptr getelementptr inbounds nuw (i8, ptr @g_zbNwkCtx, i32 45), align 1
  %tobool287.not = icmp eq i16 %bf.load283, 0
  br i1 %tobool287.not, label %if.else320, label %if.then288

if.then288:                                       ; preds = %if.then282
  %cmp305 = icmp eq i16 %10, 0
  br i1 %cmp305, label %if.end331, label %if.then314

if.then314:                                       ; preds = %if.then288
  ret i8 0

if.else320:                                       ; preds = %if.then282
  %cmp269 = icmp eq i8 %4, 0
  %or.cond457 = select i1 %cmp269, i1 false, i1 false
  br i1 %or.cond457, label %if.then328, label %if.end331

if.then328:                                       ; preds = %if.else320
  ret i8 0

if.end331:                                        ; preds = %if.else320, %if.then288, %if.end279
  %call333 = load volatile ptr, ptr null, align 4
  br i1 true, label %if.end337, label %if.then335

if.then335:                                       ; preds = %if.end331
  call void null(ptr null, i8 0)
  ret i8 0

if.end337:                                        ; preds = %if.end331
  store i8 1, ptr null, align 1
  store volatile i32 0, ptr null, align 4
  %or.cond548 = select i1 false, i1 %or.cond546.not, i1 false
  %or.cond = select i1 %or.cond546.not, i1 %or.cond548, i1 false
  br i1 %or.cond, label %if.then367, label %if.end371

if.then367:                                       ; preds = %if.end337
  %call370 = call i8 null(i16 %6, ptr null, ptr null)
  br label %if.end371

if.end371:                                        ; preds = %if.then367, %if.end337
  %cmp379 = icmp ne i16 %3, 0
  br i1 %cmp379, label %land.rhs384, label %land.end396

land.rhs384:                                      ; preds = %if.end371
  %bf.load386 = load i8, ptr null, align 1
  %bf.clear387 = and i8 %bf.load386, 1
  %cmp389 = icmp eq i8 %bf.clear387, 1
  br i1 %cmp389, label %if.then408, label %lor.rhs391

lor.rhs391:                                       ; preds = %land.rhs384
  ret i8 0

land.end396:                                      ; preds = %if.end371
  ret i8 0

if.then408:                                       ; preds = %land.rhs384
  %call414 = call i1 null(ptr null)
  ret i8 0

; uselistorder directives
  uselistorder ptr %arg, { 2, 1, 0 }
  uselistorder i16 %3, { 2, 1, 0 }
  uselistorder i8 %4, { 2, 1, 0 }
  uselistorder i8 %5, { 1, 0 }
  uselistorder i1 %or.cond546.not, { 7, 6, 5, 4, 3, 2, 1, 0 }
  uselistorder i16 %6, { 2, 1, 0 }
}

declare i8 @zb_buf_free(ptr)

; uselistorder directives
uselistorder ptr @zb_buf_free, { 2, 1, 0 }

attributes #0 = { optsize }
