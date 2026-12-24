# REQUIRES: arm
## TC32 has a single instruction state, so a call to an even address in range
## is not interworking and needs no thunk.
# RUN: llvm-mc -triple=tc32-unknown-none-elf -filetype=obj %s -o %t.o
# RUN: ld.lld --image-base=0 -Ttext=0x100 --defsym=rom_func=0x1000 %t.o -o %t
# RUN: llvm-objdump --triple=tc32 -d %t | FileCheck %s

# CHECK-NOT: Thunk
# CHECK: tjl 0x1000 
# CHECK: tjl {{.*}}<untyped>
# CHECK-NOT: Thunk

  .globl _start
_start:
  tjl rom_func
  tjl untyped
  tjex lr

  .p2align 2
untyped:
  tjex lr
