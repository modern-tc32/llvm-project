; RUN: llc -mtriple=tc32-unknown-none-elf %s -o - | FileCheck %s
; RUN: llc -mtriple=tc32-unknown-none-elf -function-sections -data-sections %s -o - \
; RUN:   | FileCheck %s --check-prefix=UNIQUE
; The assembly has to put everything where the object emitter does.
; RUN: llc -mtriple=tc32-unknown-none-elf %s -o - \
; RUN:   | llvm-mc -triple=tc32-unknown-none-elf -filetype=obj -o %t.o
; RUN: llvm-readelf -S -s %t.o | FileCheck %s --check-prefix=OBJ

@var = global i32 1
@zero = global i32 0
@constant = constant i32 2
@retained = global i32 3, section ".retention_data"
@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @plain, ptr null }]

define void @plain() {
  ret void
}

define void @aligned() align 16 {
  ret void
}

define void @custom() section ".retention_code" {
  ret void
}

; CHECK-NOT: @ {{.*}}.section
; CHECK: .section .text.plain,"ax",%progbits
; CHECK: plain:
; CHECK: .section .text.aligned,"ax",%progbits
; CHECK-NEXT: .align 4
; CHECK: aligned:
; CHECK: .section .retention_code,"ax",%progbits
; CHECK-NOT: .section
; CHECK: custom:
; CHECK: .section .data.var,"aw",%progbits
; CHECK: var:
; CHECK: .section .bss.zero,"aw",%nobits
; CHECK: zero:
; CHECK: .section .rodata.constant,"a",%progbits
; CHECK: constant:
; CHECK: .section .retention_data,"aw",%progbits
; CHECK-NOT: .section
; CHECK: retained:
; CHECK: .section .init_array,"aw",%init_array

; UNIQUE-NOT: .text.plain.plain
; UNIQUE-NOT: .data.var.var
; UNIQUE: .section .text.plain,"ax",%progbits
; UNIQUE: .section .data.var,"aw",%progbits

; OBJ-DAG: .text.plain PROGBITS
; OBJ-DAG: .retention_code PROGBITS
; OBJ-DAG: .retention_data PROGBITS
; OBJ-DAG: .bss.zero NOBITS
; OBJ-DAG: .init_array INIT_ARRAY
