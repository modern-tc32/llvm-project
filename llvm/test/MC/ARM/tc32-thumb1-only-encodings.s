@ TC32 reuses the Thumb1 "tst" and "adr" encodings, so neither may be accepted
@ for it. Every other Thumb target keeps both.
@ RUN: llvm-mc -triple=thumbv4t --show-encoding %s | FileCheck %s
@ RUN: llvm-mc -triple=thumbv5te --show-encoding %s | FileCheck %s
@ RUN: not llvm-mc -triple=tc32 %s 2>&1 | FileCheck %s --check-prefix=TC32

  .syntax unified
  tst r0, r1
  adr r0, x
  .p2align 2
x:

@ CHECK: tst r0, r1 @ encoding: [0x08,0x42]
@ CHECK: adr r0, x  @ encoding: [A,0xa0]

@ TC32: :8:3: error:
@ TC32: :9:3: error:
