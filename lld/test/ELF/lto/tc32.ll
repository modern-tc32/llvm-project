; REQUIRES: arm
;; A tc32 bitcode file selects EM_TC32, not EM_ARM.

; RUN: llvm-as %s -o %t.o
; RUN: ld.lld %t.o -o %t
; RUN: llvm-readobj -h %t | FileCheck %s

; CHECK: Machine: EM_TC32

target datalayout = "e-m:e-p:32:32-Fi8-i64:64-v128:64:128-a:0:32-n32-S64"
target triple = "tc32-unknown-none-elf"

define void @_start() {
  ret void
}
