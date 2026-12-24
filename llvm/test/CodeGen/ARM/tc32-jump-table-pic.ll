; RUN: llc -mtriple=tc32-unknown-none-elf -relocation-model=static -verify-machineinstrs < %s | FileCheck %s --check-prefixes=CHECK,STATIC
; RUN: llc -mtriple=tc32-unknown-none-elf -relocation-model=pic -verify-machineinstrs < %s | FileCheck %s --check-prefixes=CHECK,REL
; RUN: llc -mtriple=tc32-unknown-none-elf -relocation-model=ropi -verify-machineinstrs < %s | FileCheck %s --check-prefixes=CHECK,REL
; RUN: llc -mtriple=tc32-unknown-none-elf -relocation-model=pic -filetype=obj < %s | llvm-objdump -d -r - | FileCheck %s --check-prefix=OBJ

; The table of a relocatable image holds offsets, so the dispatch has to add the
; table address back before it writes PC.

define i32 @sw(i32 %k, i32 %x) {
; CHECK-LABEL: sw:
; CHECK:       tshftl [[IDX:r[0-7]]], [[IDX]], #2
; CHECK-NEXT:  tadd [[IDX]], pc
; CHECK-NEXT:  tloadr [[IDX]], {{\[}}[[IDX]], #8]
; STATIC-NEXT: nop
; REL-NEXT:    tadd [[IDX]], pc
; CHECK-NEXT:  nop
; CHECK-NEXT:  tmov pc, [[IDX]]
; CHECK-NEXT:  .align 2
; CHECK-NEXT:  [[JTI:\.LJTI0_0]]:
; STATIC-NEXT: .long .LBB0_{{[0-9]+}}+1
; REL-NEXT:    .long .LBB0_{{[0-9]+}}-[[JTI]]+4
; REL-NEXT:    .long .LBB0_{{[0-9]+}}-[[JTI]]+4
; REL-NEXT:    .long .LBB0_{{[0-9]+}}-[[JTI]]+4
; REL-NEXT:    .long .LBB0_{{[0-9]+}}-[[JTI]]+4
; REL-NEXT:    .long .LBB0_{{[0-9]+}}-[[JTI]]+4
;
; Relative entries are resolved by the assembler.
; OBJ-LABEL: <sw>:
; OBJ:       tmov pc, r0
; OBJ-NOT:   R_TC32
; OBJ:       tjex lr
entry:
  switch i32 %k, label %def [
    i32 0, label %c0
    i32 1, label %c1
    i32 2, label %c2
    i32 3, label %c3
    i32 4, label %c4
  ]

c0:
  %add = add i32 %x, 11
  ret i32 %add

c1:
  %mul = mul i32 %x, 3
  ret i32 %mul

c2:
  %xor = xor i32 %x, 85
  ret i32 %xor

c3:
  %sub = sub i32 %x, 7
  ret i32 %sub

c4:
  %shl = shl i32 %x, 5
  ret i32 %shl

def:
  ret i32 0
}
