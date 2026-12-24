; RUN: not llc -mtriple=tc32-unknown-none-elf %s -o /dev/null 2>&1 | FileCheck %s

; These instructions are rewritten in IR, which replaces the whole asm string.
; Anything else in that string must not be dropped silently.

target triple = "tc32-unknown-none-elf"

; CHECK: error: {{.*}}only as the single instruction
define i32 @save_and_disable() {
  %v = call i32 asm sideeffect "mrs $0, PRIMASK\0A\09cpsid i", "=r"()
  ret i32 %v
}

; CHECK: error: {{.*}}only as the single instruction
define void @disable_then_nop() {
  call void asm sideeffect "cpsid i; nop", ""()
  ret void
}

; CHECK: error: {{.*}}only as the single instruction
define void @nop_then_enable() {
  call void asm sideeffect "nop\0Acpsie i", ""()
  ret void
}

; CHECK: error: {{.*}}only the i flag
define void @disable_faults() {
  call void asm sideeffect "cpsid f", ""()
  ret void
}
